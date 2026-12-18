// Copyright (C) 2026 Fiber
//
// All rights reserved. This script, including its code and logic, is the
// exclusive property of Fiber. Redistribution, reproduction,
// or modification of any part of this script is strictly prohibited
// without prior written permission from Fiber.
//
// Conditions of use:
// - The code may not be copied, duplicated, or used, in whole or in part,
//   for any purpose without explicit authorization.
// - Redistribution of this code, with or without modification, is not
//   permitted unless expressly agreed upon by Fiber.
// - The name "Fiber" and any associated branding, logos, or
//   trademarks may not be used to endorse or promote derived products
//   or services without prior written approval.
//
// Disclaimer:
// THIS SCRIPT AND ITS CODE ARE PROVIDED "AS IS" WITHOUT WARRANTY OF ANY KIND,
// EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE, OR NON-INFRINGEMENT. IN NO EVENT SHALL
// Fiber BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL,
// EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING BUT NOT LIMITED TO LOSS OF USE,
// DATA, PROFITS, OR BUSINESS INTERRUPTION) ARISING OUT OF OR RELATED TO THE USE
// OR INABILITY TO USE THIS SCRIPT, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
//
// Unauthorized copying or reproduction of this script, in whole or in part,
// is a violation of applicable intellectual property laws and will result
// in legal action.

import 'package:analysis_server_plugin/edit/dart/correction_producer.dart';
import 'package:analysis_server_plugin/edit/dart/dart_fix_kind_priority.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';
import 'package:fiber_services_lints/src/analysis/services/extraction.dart';
import 'package:fiber_services_lints/src/analysis/services/hook_body.dart';
import 'package:fiber_services_lints/src/analysis/services/override_work.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_extension.dart';
import 'package:fiber_services_lints/src/analysis/services/service_types.dart';
import 'package:fiber_services_lints/src/analysis/services/stream_listen.dart';
import 'package:fiber_services_lints/src/fixes/lifecycle/close_in_dispose.dart';

/// The quick fix of `service_overrides_call_extension`: moves the statement
/// into a new method of the extension below the service, creating the
/// extension when there is none, and calls it in its place.
///
/// ```dart
/// _database = await ServicesTables.open();
/// final now = _clock.now();
/// return _budget.value;
///
/// // become
///
/// await openDatabase();
/// final now = readNow();
/// return readBudget();
/// ```
///
/// A statement is moved whole, a local variable keeps its declaration and
/// only its value moves, and a `return` or an arrow body keeps its
/// `return` or its `=>`. A method of the extension that already does the
/// same is called rather than written twice. When the statement cannot
/// move whole, such as an `if` or a loop, or a statement that writes a
/// local variable, the value the work reads moves alone:
/// `if (_isSyncing.value) return;` becomes `if (readIsSyncing()) return;`.
/// The fix writes nothing for a `throw`, nor for a value that is written to.
final class ExtractToServiceExtension extends ResolvedCorrectionProducer {
  /// The fix kind.
  static const kind = FixKind(
    'fiber.fix.extractToServiceExtension',
    DartFixKindPriority.standard,
    'Move it to a method of the extension',
  );

  /// The fix for the diagnostic of [context].
  ExtractToServiceExtension({required super.context});

  @override
  CorrectionApplicability get applicability => CorrectionApplicability.singleLocation;

  @override
  FixKind get fixKind => kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final declaration = node.thisOrAncestorOfType<ClassDeclaration>();
    final service = declaration == null ? null : ServiceDeclaration.of(declaration);
    if (service == null) return;
    final unit = unitResult.unit;
    final offset = diagnosticOffset ?? selectionOffset;
    final works = OverrideWork.of(service: service, unit: unit);
    final work = works.where((entry) => entry.node.offset == offset).firstOrNull;
    if (work == null) return;
    final content = unitResult.content;
    final extension = ServiceExtension(service: service, unit: unit, content: content);
    final statement = work.statement;
    final setter = _setterOf(statement: statement, works: works, extension: extension);
    if (setter != null) {
      await builder.addDartFileEdit(file, (builder) {
        builder.addSimpleReplacement(SourceRange(statement.offset, statement.length), setter.call);
        if (!setter.isReused) {
          extension.addMember(builder: builder, member: setter.method);
        }
      });
      return;
    }
    if (await _cancelInSubscriptions(builder: builder, statement: statement, extension: extension)) return;
    final replaced = switch (statement) {
      ExpressionStatement() => statement,
      VariableDeclarationStatement(:final variables) when variables.variables.length == 1 =>
        variables.variables.single.initializer,
      ReturnStatement(:final expression) => expression,
      Expression() => statement,
      _ => null,
    };
    final value = _valueOf(work.node);
    final whole = replaced == null || _callsTheExtension(replaced: replaced, extension: extension)
        ? null
        : _extract(replaced: replaced, name: Extraction.nameOf(statement));
    final target = whole != null ? replaced : value;
    if (target == null) return;
    final named = whole != null ? statement : value;
    final same = extension.methods
        .where((method) => _extract(replaced: target, name: method.name.lexeme)?.method == _textOf(method))
        .firstOrNull;
    final name = same?.name.lexeme ?? extension.freeName(Extraction.nameOf(named ?? target));
    if (name == null) return;
    final extraction = _extract(replaced: target, name: name);
    if (extraction == null) return;
    final replacedNode = target;
    await builder.addDartFileEdit(file, (builder) {
      builder.addSimpleReplacement(SourceRange(replacedNode.offset, replacedNode.length), extraction.call);
      if (same == null) {
        extension.addMember(builder: builder, member: extraction.method);
      }
    });
  }

  /// [statement] as the call of a method that sets a field to the value it
  /// is given, when [statement] assigns a value that reads no member of
  /// the service, such as `_volume.value = target * step / steps`, or sets
  /// a preference to it, `await _token.set(token)`: the method
  /// `setVolume(double volume)` then serves every value written to the
  /// same field, `setVolume(0)` included. A preference set to `null` is
  /// cleared by a method without parameter, `clearToken()`.
  _Setter? _setterOf({
    required AstNode statement,
    required List<OverrideWork> works,
    required ServiceExtension extension,
  }) {
    final isStatement = statement is ExpressionStatement;
    final expression = statement is ExpressionStatement ? statement.expression : statement;
    if (expression is! Expression) return null;
    final isAwaited = expression is AwaitExpression;
    final bare = expression is AwaitExpression ? expression.expression : expression;
    final Expression target;
    final Expression value;
    final DartType? type;
    final DartType? returned;
    final String Function(String target, String parameter) bodyOf;
    final String verb;
    if (bare is AssignmentExpression && bare.operator.lexeme == '=' && !isAwaited && isStatement) {
      target = bare.leftHandSide;
      value = bare.rightHandSide;
      type = bare.writeType;
      returned = null;
      bodyOf = (target, parameter) => '$target = $parameter';
      verb = 'set';
      if (!_isFieldChain(target)) return null;
    } else if (bare is MethodInvocation &&
        bare.methodName.name == 'set' &&
        bare.argumentList.arguments.length == 1 &&
        bare.argumentList.arguments.single is! NamedArgument &&
        bare.target != null) {
      target = bare.target!;
      value = bare.argumentList.arguments.single.argumentExpression;
      final method = bare.methodName.element;
      type = method is MethodElement ? method.formalParameters.firstOrNull?.type : null;
      returned = bare.staticType;
      bodyOf = (target, parameter) => '$target.set($parameter)';
      verb = ServiceTypes.isPreference(target.staticType) ? 'save' : 'set';
      if (target is! SimpleIdentifier || !_isOwnVariable(target.element)) return null;
    } else {
      return null;
    }
    if (value is SimpleIdentifier || type == null || type is DynamicType || type is InvalidType) return null;
    if (works.any((work) => work.node.offset >= value.offset && work.node.end <= value.end)) return null;
    final root = Extraction.rootNameOf(target);
    if (root == null) return null;
    final name = root.replaceFirst(RegExp('^_+'), '');
    final content = unitResult.content;
    final targetSource = content.substring(target.offset, target.end);
    final returnedText = returned == null || returned is VoidType ? 'void' : returned.getDisplayString();
    final isCleared = value is NullLiteral;
    final parameter = RegExp('\\b$name\\b').hasMatch(targetSource) ? 'value' : name;
    final base = '${isCleared ? 'clear' : verb}${StreamListen.capitalized(name)}';
    String methodOf(String method) => isCleared
        ? '  $returnedText $method() => ${bodyOf(targetSource, 'null')};'
        : '  $returnedText $method(${type!.getDisplayString()} $parameter) => ${bodyOf(targetSource, parameter)};';
    final same = extension.methods.where((method) => methodOf(method.name.lexeme) == _textOf(method)).firstOrNull;
    final chosen = same?.name.lexeme ?? extension.freeName(base);
    if (chosen == null) return null;
    final argument = isCleared ? '' : content.substring(value.offset, value.end);
    return _Setter(
      method: methodOf(chosen),
      call: '${isAwaited ? 'await ' : ''}$chosen($argument)${isStatement ? ';' : ''}',
      isReused: same != null,
    );
  }

  /// Moves the cancel of a subscription written in `dispose()`, as
  /// `await _networkSub?.cancel();`, into `cancelSubscriptions()` with
  /// every other cancel of `dispose()`, as `service_closes_resources`
  /// writes it, rather than into a method of its own. Whether it did.
  Future<bool> _cancelInSubscriptions({
    required ChangeBuilder builder,
    required AstNode statement,
    required ServiceExtension extension,
  }) async {
    final dispose = statement.thisOrAncestorOfType<MethodDeclaration>();
    if (dispose == null || dispose.name.lexeme != 'dispose' || _cancelledOf(statement) == null) return false;
    final body = dispose.body;
    final cancels = switch (body) {
      BlockFunctionBody(:final block) => block.statements.where((entry) => _cancelledOf(entry) != null).toList(),
      ExpressionFunctionBody() => <AstNode>[statement],
      _ => <AstNode>[],
    };
    if (!cancels.contains(statement)) return false;
    const name = CloseInDispose.cancelSubscriptions;
    final helper = extension.methods.where((method) => method.name.lexeme == name).firstOrNull;
    final isCalled = HookBody.of(
      service: extension.service,
      unit: unitResult.unit,
      name: 'dispose',
    ).contains((node) => node is MethodInvocation && node.target == null && node.methodName.name == name);
    final moved = <String>[for (final cancel in cancels) 'await ${_cancelledOf(cancel)!.toSource()};'];
    final content = unitResult.content;
    await builder.addDartFileEdit(file, (builder) {
      if (helper == null) {
        extension.addMember(
          builder: builder,
          member: '  Future<void> $name() async {\n    ${moved.join('\n    ')}\n  }',
        );
      } else {
        CloseInDispose.addTo(builder: builder, helper: helper, statements: moved);
      }
      for (final cancel in cancels) {
        final isFirst = cancel == cancels.first && !isCalled;
        if (cancel is Expression) {
          final bare = cancel is AwaitExpression ? cancel.expression : cancel;
          builder.addSimpleReplacement(SourceRange(bare.offset, bare.length), '$name()');
        } else if (isFirst) {
          final isAwaited = body.isAsynchronous;
          builder.addSimpleReplacement(
            SourceRange(cancel.offset, cancel.length),
            '${isAwaited ? 'await ' : ''}$name();',
          );
        } else {
          final start = content.lastIndexOf('\n', cancel.offset - 1) + 1;
          final newline = content.indexOf('\n', cancel.end);
          builder.addDeletion(SourceRange(start, (newline < 0 ? cancel.end : newline + 1) - start));
        }
      }
    });
    return true;
  }

  /// The cancel of a subscription field that [statement] does, as
  /// `_networkSub?.cancel()` for `await _networkSub?.cancel();`.
  static MethodInvocation? _cancelledOf(AstNode statement) {
    var expression = statement is ExpressionStatement ? statement.expression : statement;
    if (expression is AwaitExpression) expression = expression.expression;
    if (expression is! MethodInvocation || expression.methodName.name != 'cancel') return null;
    if (expression.argumentList.arguments.isNotEmpty) return null;
    final target = expression.target;
    if (target is! SimpleIdentifier || !_isInstanceField(target.element)) return null;
    return StreamListen.isSubscription(target.staticType) ? expression : null;
  }

  /// Whether [element] is a field of the service or a variable of its file,
  /// such as a preference.
  static bool _isOwnVariable(Element? element) {
    final variable = element is PropertyAccessorElement ? element.variable : element;
    return (variable is FieldElement && !variable.isStatic) || variable is TopLevelVariableElement;
  }

  /// Whether [replaced] already calls a method of the extension, such as
  /// `await sendEmail(_lastAmountCents)`: only the value it is given moves,
  /// `sendEmail(readLastAmountCents())`, rather than the call into a second
  /// method that only calls the first.
  static bool _callsTheExtension({required AstNode replaced, required ServiceExtension extension}) {
    var expression = replaced is ExpressionStatement ? replaced.expression : replaced;
    if (expression is AwaitExpression) expression = expression.expression;
    return expression is MethodInvocation &&
        expression.target == null &&
        extension.isMember(expression.methodName.element);
  }

  /// Whether [target] only reads fields of the service, such as
  /// `_volume.value`, so that a method of the extension writes it as is.
  static bool _isFieldChain(Expression target) => switch (target) {
    SimpleIdentifier(:final element) => _isInstanceField(element),
    PrefixedIdentifier(:final prefix, :final identifier) =>
      _isInstanceField(prefix.element) && identifier.name == 'value',
    PropertyAccess(target: final SimpleIdentifier owner, :final propertyName) =>
      _isInstanceField(owner.element) && propertyName.name == 'value',
    _ => false,
  };

  static bool _isInstanceField(Element? element) {
    final variable = element is PropertyAccessorElement ? element.variable : element;
    return variable is FieldElement && !variable.isStatic;
  }

  /// The value [work] reads, when its statement cannot move whole: the
  /// chain of getters, calls and indexes it starts, such as
  /// `_items.value[index].quantity` in the header of a loop, which becomes
  /// `readItems(index)`. Null when the value is written to.
  static Expression? _valueOf(AstNode work) {
    if (work is! Expression) return null;
    var value = work;
    while (true) {
      final parent = value.parent;
      final isChained = switch (parent) {
        PropertyAccess(:final target) => target == value,
        PrefixedIdentifier(:final prefix) => prefix == value,
        MethodInvocation(:final target) => target == value,
        IndexExpression(:final target) => target == value,
        PostfixExpression(:final operator) => operator.lexeme == '!',
        _ => false,
      };
      if (!isChained || parent is! Expression) break;
      value = parent;
    }
    final parent = value.parent;
    final isWritten =
        (parent is AssignmentExpression && parent.leftHandSide == value) ||
        (parent is PostfixExpression && parent.operator.lexeme != '!') ||
        (parent is PrefixExpression && (parent.operator.lexeme == '++' || parent.operator.lexeme == '--'));
    if (isWritten || value is SimpleIdentifier && value.parent is MethodInvocation) return null;
    return value;
  }

  Extraction? _extract({required AstNode replaced, required String name}) => switch (replaced) {
    ExpressionStatement() => Extraction.ofStatement(statement: replaced, name: name, content: unitResult.content),
    Expression() when _isEffect(replaced) => Extraction.ofEffect(
      expression: replaced,
      name: name,
      content: unitResult.content,
    ),
    Expression() => Extraction.ofValue(expression: replaced, name: name, content: unitResult.content),
    _ => null,
  };

  /// Whether [expression] is the arrow body of a function that returns
  /// nothing, such as `init() async => _xSub = ...listen(...)`, so it runs
  /// for what it does.
  static bool _isEffect(Expression expression) {
    final body = expression.parent;
    if (body is! ExpressionFunctionBody) return false;
    final function = body.parent;
    final returned = switch (function) {
      MethodDeclaration(:final returnType) => returnType?.type,
      FunctionExpression(:final parent) when parent is FunctionDeclaration => parent.returnType?.type,
      _ => null,
    };
    if (returned == null) return false;
    if (returned is VoidType) return true;
    return returned is InterfaceType &&
        returned.isDartAsyncFuture &&
        returned.typeArguments.length == 1 &&
        returned.typeArguments.single is VoidType;
  }

  String _textOf(MethodDeclaration method) => '  ${unitResult.content.substring(method.offset, method.end).trim()}';
}

/// The method that sets a field, and its call.
final class _Setter {
  final String method;
  final String call;
  final bool isReused;

  const _Setter({required this.method, required this.call, required this.isReused});
}
