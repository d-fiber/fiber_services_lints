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
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_dart.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';
import 'package:fiber_services_lints/src/analysis/services/helper_name.dart';
import 'package:fiber_services_lints/src/analysis/services/hook_body.dart';
import 'package:fiber_services_lints/src/analysis/services/owned_resource.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_extension.dart';
import 'package:fiber_services_lints/src/analysis/services/stream_listen.dart';

/// The quick fix of `service_closes_resources`: releases the field in a
/// method of the extension of the service, and calls that method from
/// `dispose()`, after what it already calls, as
/// `service_overrides_call_extension` asks. It writes that `dispose()` as
/// the last hook of the class when there is none, and turns an arrow
/// `dispose()` into a block when it adds a second call.
///
/// A subscription to a stream is cancelled in one method for all of them,
/// `cancelSubscriptions()`; any other resource gets a method of its own,
/// its release and its name, such as `closeIsSyncing()`:
///
/// ```dart
/// @override
/// Future<void> dispose() async {
///   await cancelSubscriptions();
///   await closeIsSyncing();
/// }
///
/// extension on SyncServiceImpl {
///   Future<void> cancelSubscriptions() async {
///     await _networkSub?.cancel();
///     await _userSub?.cancel();
///   }
///
///   Future<void> closeIsSyncing() => _isSyncing.close();
/// }
/// ```
final class CloseInDispose extends ResolvedCorrectionProducer {
  /// The method of the extension that cancels every subscription.
  static const String cancelSubscriptions = 'cancelSubscriptions';

  /// The fix kind.
  static const kind = FixKind('fiber.fix.closeInDispose', DartFixKindPriority.standard, "Release it in 'dispose()'");

  /// The fix for the diagnostic of [context].
  CloseInDispose({required super.context});

  @override
  CorrectionApplicability get applicability => CorrectionApplicability.singleLocation;

  @override
  FixKind get fixKind => kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final variable = node.thisOrAncestorOfType<VariableDeclaration>();
    final declaration = node.thisOrAncestorOfType<ClassDeclaration>();
    final service = declaration == null ? null : ServiceDeclaration.of(declaration);
    final body = declaration?.body;
    if (variable == null || service == null || body is! BlockClassBody) return;
    final unit = unitResult.unit;
    final resource = OwnedResource.unreleasedOf(
      service: service,
      unit: unit,
    ).where((entry) => entry.variable == variable).firstOrNull;
    if (resource == null) return;
    final extension = ServiceExtension(service: service, unit: unit, content: unitResult.content);
    final dispose = body.members
        .whereType<MethodDeclaration>()
        .where((member) => member.name.lexeme == 'dispose')
        .firstOrNull;
    final isSubscription = StreamListen.isSubscription(variable.declaredFragment?.element.type);
    final existing = isSubscription
        ? extension.methods.where((method) => method.name.lexeme == cancelSubscriptions).firstOrNull
        : null;
    final base = '${resource.release}${StreamListen.capitalized(resource.name)}';
    final same = isSubscription
        ? null
        : extension.methods.where((method) => HelperName.of(method)?.name == base).firstOrNull;
    final name = isSubscription ? cancelSubscriptions : same?.name.lexeme ?? extension.freeName(base);
    if (name == null) return;
    final isAsync = isSubscription || resource.isAsync;
    final isCalled = HookBody.of(
      service: service,
      unit: unit,
      name: 'dispose',
    ).contains((node) => node is MethodInvocation && node.target == null && node.methodName.name == name);
    final disposeBody = dispose?.body;
    await builder.addDartFileEdit(file, (builder) {
      if (existing != null) {
        _addToHelper(builder: builder, helper: existing, resource: resource);
      } else if (same == null) {
        extension.addMember(
          builder: builder,
          member: _helperOf(name: name, resource: resource, isAsync: isAsync),
        );
      }
      if (isCalled) return;
      final call = '$name()';
      switch (disposeBody) {
        case null:
          _addDispose(builder: builder, body: body, call: call, isAsync: isAsync);
        case BlockFunctionBody():
          _addToBlock(builder: builder, body: disposeBody, call: call, isAsync: isAsync);
        case ExpressionFunctionBody():
          _turnIntoBlock(builder: builder, body: disposeBody, call: call, isAsync: isAsync);
        default:
          break;
      }
    });
  }

  static String _helperOf({required String name, required OwnedResource resource, required bool isAsync}) {
    if (!isAsync) return '  void $name() => ${resource.call};';
    final isNullable = resource.isNullable || !resource.isAsync;
    return '  Future<void> $name()${isNullable ? ' async' : ''} => ${resource.call};';
  }

  void _addToHelper({
    required DartFileEditBuilder builder,
    required MethodDeclaration helper,
    required OwnedResource resource,
  }) => addTo(
    builder: builder,
    helper: helper,
    statements: <String>['${resource.isAsync ? 'await ' : ''}${resource.call};'],
  );

  /// Adds [statements] at the end of [helper], making it `async` and a
  /// block when it is not yet.
  static void addTo({
    required DartFileEditBuilder builder,
    required MethodDeclaration helper,
    required List<String> statements,
  }) {
    final body = helper.body;
    final added = statements.join('\n    ');
    if (body is BlockFunctionBody) {
      final existing = body.block.statements;
      if (!body.isAsynchronous) {
        builder.addSimpleInsertion(body.offset, 'async ');
      }
      if (existing.isEmpty) {
        builder.addSimpleReplacement(SourceRange(body.block.offset, body.block.length), '{\n    $added\n  }');
        return;
      }
      builder.addSimpleInsertion(existing.last.end, '\n    $added');
      return;
    }
    if (body is! ExpressionFunctionBody) return;
    final expression = body.expression;
    final first = '${_isAwaitable(expression) ? 'await ' : ''}${expression.toSource()};';
    builder.addSimpleReplacement(SourceRange(body.offset, body.length), 'async {\n    $first\n    $added\n  }');
  }

  void _addDispose({
    required DartFileEditBuilder builder,
    required BlockClassBody body,
    required String call,
    required bool isAsync,
  }) {
    final method =
        '  @override\n'
        '  ${isAsync ? 'Future<void>' : 'void'} dispose() => $call;\n';
    final bracket = body.rightBracket.offset;
    final subscriptions = body.members.where(
      (member) =>
          member is FieldDeclaration &&
          member.fields.variables.every(
            (variable) => StreamListen.isSubscription(variable.declaredFragment?.element.type),
          ),
    );
    final firstSubscription = subscriptions.where((member) {
      final index = body.members.indexOf(member);
      return body.members.skip(index).every(subscriptions.contains);
    }).firstOrNull;
    if (body.members.isEmpty) {
      builder.addSimpleReplacement(
        SourceRange(body.leftBracket.offset, bracket + 1 - body.leftBracket.offset),
        '{\n$method}',
      );
      return;
    }
    if (firstSubscription != null) {
      builder.addSimpleInsertion(_lineStartOf(firstSubscription.offset), '$method\n');
      return;
    }
    builder.addSimpleInsertion(_lineStartOf(bracket), '\n$method');
  }

  void _addToBlock({
    required DartFileEditBuilder builder,
    required BlockFunctionBody body,
    required String call,
    required bool isAsync,
  }) {
    final statements = body.block.statements;
    if (statements.isEmpty) {
      builder.addSimpleReplacement(SourceRange(body.offset, body.length), '=> $call;');
      return;
    }
    final isAwaitable = body.isAsynchronous || !_returnsValue(body);
    if (isAsync && isAwaitable && !body.isAsynchronous) {
      builder.addSimpleInsertion(body.offset, 'async ');
    }
    builder.addSimpleInsertion(statements.last.end, '\n    ${isAsync && isAwaitable ? 'await ' : ''}$call;');
  }

  void _turnIntoBlock({
    required DartFileEditBuilder builder,
    required ExpressionFunctionBody body,
    required String call,
    required bool isAsync,
  }) {
    final expression = body.expression;
    final inner = expression is AwaitExpression ? expression.expression : expression;
    final isAwaited = _isAwaitable(inner);
    final first = '${isAwaited ? 'await ' : ''}${inner.toSource()};';
    final isBlockAsync = isAwaited || isAsync || body.isAsynchronous;
    builder.addSimpleReplacement(
      SourceRange(body.offset, body.length),
      '${isBlockAsync ? 'async ' : ''}{\n    $first\n    ${isAsync ? 'await ' : ''}$call;\n  }',
    );
  }

  int _lineStartOf(int offset) => unitResult.content.lastIndexOf('\n', offset - 1) + 1;

  static bool _isAwaitable(Expression expression) {
    final type = expression.staticType;
    return type != null && (type.isDartAsyncFuture || type.isDartAsyncFutureOr);
  }

  static bool _returnsValue(BlockFunctionBody body) {
    final finder = _ValueReturns();
    body.accept(finder);
    return finder.isFound;
  }
}

/// Finds a `return` with a value, which an `async` body would change.
final class _ValueReturns extends RecursiveAstVisitor<void> {
  bool isFound = false;

  @override
  void visitReturnStatement(ReturnStatement node) {
    if (node.expression != null) {
      isFound = true;
    }
  }

  @override
  void visitFunctionExpression(FunctionExpression node) {}
}
