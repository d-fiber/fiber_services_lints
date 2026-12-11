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
import 'package:fiber_services_lints/src/analysis/services/owned_resource.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';

/// The quick fix of `service_closes_resources`: releases the field in the
/// `dispose()` of the implementation, after what it already releases, and
/// writes that `dispose()` as the last member of the class when there is
/// none. An arrow `dispose()` becomes a block, which keeps its expression
/// as the first statement.
///
/// ```dart
/// @override
/// Future<void> dispose() => _tasks.close();
///
/// // becomes
///
/// @override
/// Future<void> dispose() async {
///   await _tasks.close();
///   await _isSyncing.close();
/// }
/// ```
final class CloseInDispose extends ResolvedCorrectionProducer {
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
    final resource = OwnedResource.unreleasedOf(
      service: service,
      unit: unitResult.unit,
    ).where((entry) => entry.variable == variable).firstOrNull;
    if (resource == null) return;
    final dispose = body.members
        .whereType<MethodDeclaration>()
        .where((member) => member.name.lexeme == 'dispose')
        .firstOrNull;
    final disposeBody = dispose?.body;
    await builder.addDartFileEdit(file, (builder) {
      switch (disposeBody) {
        case null:
          _addDispose(builder: builder, body: body, resource: resource);
        case BlockFunctionBody():
          _addToBlock(builder: builder, body: disposeBody, resource: resource);
        case ExpressionFunctionBody():
          _turnIntoBlock(builder: builder, body: disposeBody, resource: resource);
        default:
          break;
      }
    });
  }

  void _addDispose({
    required DartFileEditBuilder builder,
    required BlockClassBody body,
    required OwnedResource resource,
  }) {
    final method =
        '  @override\n'
        '  Future<void> dispose() async {\n'
        '    ${resource.statement(isAwaitable: true)}\n'
        '  }\n';
    final bracket = body.rightBracket.offset;
    if (body.members.isEmpty) {
      builder.addSimpleReplacement(
        SourceRange(body.leftBracket.offset, bracket + 1 - body.leftBracket.offset),
        '{\n$method}',
      );
      return;
    }
    builder.addSimpleInsertion(_lineStartOf(bracket), '\n$method');
  }

  void _addToBlock({
    required DartFileEditBuilder builder,
    required BlockFunctionBody body,
    required OwnedResource resource,
  }) {
    final isAwaitable = body.isAsynchronous || !_returnsValue(body);
    final statement = resource.statement(isAwaitable: isAwaitable);
    if (resource.isAsync && isAwaitable && !body.isAsynchronous) {
      builder.addSimpleInsertion(body.offset, 'async ');
    }
    final statements = body.block.statements;
    if (statements.isEmpty) {
      final block = body.block;
      builder.addSimpleReplacement(SourceRange(block.offset, block.length), '{\n    $statement\n  }');
      return;
    }
    builder.addSimpleInsertion(statements.last.end, '\n    $statement');
  }

  void _turnIntoBlock({
    required DartFileEditBuilder builder,
    required ExpressionFunctionBody body,
    required OwnedResource resource,
  }) {
    final expression = body.expression;
    final type = expression.staticType;
    final isAwaited = body.isAsynchronous || (type != null && (type.isDartAsyncFuture || type.isDartAsyncFutureOr));
    final first = '${isAwaited ? 'await ' : ''}${expression.toSource()};';
    final isAsync = isAwaited || resource.isAsync;
    builder.addSimpleReplacement(
      SourceRange(body.offset, body.length),
      '${isAsync ? 'async ' : ''}{\n    $first\n    ${resource.statement(isAwaitable: true)}\n  }',
    );
  }

  int _lineStartOf(int offset) => unitResult.content.lastIndexOf('\n', offset - 1) + 1;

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
