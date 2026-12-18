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
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';
import 'package:fiber_services_lints/src/analysis/services/extraction.dart';
import 'package:fiber_services_lints/src/analysis/services/override_work.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_extension.dart';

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
    final work = OverrideWork.of(
      service: service,
      unit: unit,
    ).where((entry) => entry.node.offset == offset).firstOrNull;
    if (work == null) return;
    final content = unitResult.content;
    final extension = ServiceExtension(service: service, unit: unit, content: content);
    final statement = work.statement;
    final replaced = switch (statement) {
      ExpressionStatement() => statement,
      VariableDeclarationStatement(:final variables) when variables.variables.length == 1 =>
        variables.variables.single.initializer,
      ReturnStatement(:final expression) => expression,
      Expression() => statement,
      _ => null,
    };
    final value = _valueOf(work.node);
    final whole = replaced == null
        ? null
        : _extract(replaced: replaced, name: extension.freeName(Extraction.nameOf(statement)));
    final target = whole != null ? replaced : value;
    if (target == null) return;
    final named = whole != null ? statement : value;
    final same = extension.methods
        .where((method) => _extract(replaced: target, name: method.name.lexeme)?.method.trim() == _textOf(method))
        .firstOrNull;
    final extraction = _extract(
      replaced: target,
      name: same?.name.lexeme ?? extension.freeName(Extraction.nameOf(named ?? target)),
    );
    if (extraction == null) return;
    final replacedNode = target;
    await builder.addDartFileEdit(file, (builder) {
      builder.addSimpleReplacement(SourceRange(replacedNode.offset, replacedNode.length), extraction.call);
      if (same == null) {
        extension.addMember(builder: builder, member: extraction.method);
      }
    });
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

  String _textOf(MethodDeclaration method) => unitResult.content.substring(method.offset, method.end).trim();
}
