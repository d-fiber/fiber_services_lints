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
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';
import 'package:fiber_services_lints/src/analysis/layout/indentation.dart';

/// The quick fix of `initialize_functions` for a private function of
/// `lib/init.dart` that one `@Initialize()` function calls once: writes its
/// statements in place of the call, and removes it.
///
/// ```dart
/// @Initialize()
/// Future<void> openDatabase() async {
///   await _migrate();
/// }
///
/// Future<void> _migrate() async {
///   await Database.migrate();
/// }
///
/// // becomes
///
/// @Initialize()
/// Future<void> openDatabase() async {
///   await Database.migrate();
/// }
/// ```
///
/// It is offered for a function without parameter nor `return`, called
/// alone as a statement of a block, and awaited when it is `async`.
final class InlineIntoInitialize extends ResolvedCorrectionProducer {
  /// The fix kind.
  static const kind = FixKind(
    'fiber.fix.inlineIntoInitialize',
    DartFixKindPriority.standard,
    'Write it in the @Initialize() function that calls it',
  );

  /// The fix for the diagnostic of [context].
  InlineIntoInitialize({required super.context});

  @override
  CorrectionApplicability get applicability => CorrectionApplicability.singleLocation;

  @override
  FixKind get fixKind => kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final function = node.thisOrAncestorOfType<FunctionDeclaration>();
    final element = function?.declaredFragment?.element;
    if (function == null || element == null || function.parent is! CompilationUnit) return;
    final expression = function.functionExpression;
    final body = expression.body;
    final hasParameters = (expression.parameters?.parameters ?? const <FormalParameter>[]).isNotEmpty;
    if (!function.name.lexeme.startsWith('_') || hasParameters || expression.typeParameters != null) return;
    if (body.isGenerator || _hasReturn(body)) return;
    final uses = _Uses(element);
    unitResult.unit.accept(uses);
    if (uses.found.length != 1) return;
    final call = uses.found.single.parent;
    if (call is! MethodInvocation || call.target != null || call.argumentList.arguments.isNotEmpty) return;
    final awaited = call.parent;
    final statement = awaited is AwaitExpression ? awaited.parent : awaited;
    if (statement is! ExpressionStatement || statement.parent is! Block) return;
    if (body.isAsynchronous && awaited is! AwaitExpression) return;
    final content = unitResult.content;
    final indent = Indentation.of(content: content, offset: statement.offset).length;
    final String text;
    if (body is BlockFunctionBody) {
      final statements = body.block.statements;
      if (statements.isEmpty) return;
      final from = Indentation.of(content: content, offset: statements.first.offset).length;
      final start = statements.first.offset;
      text = Indentation.shift(text: content.substring(start, statements.last.end), by: indent - from);
    } else if (body is ExpressionFunctionBody) {
      final source = body.expression.toSource();
      text = body.isAsynchronous && !source.startsWith('await ') ? 'await $source;' : '$source;';
    } else {
      return;
    }
    final start = _lineStartBefore(function.offset);
    await builder.addDartFileEdit(file, (builder) {
      builder
        ..addSimpleReplacement(SourceRange(statement.offset, statement.length), text)
        ..addDeletion(SourceRange(start, function.end - start));
    });
  }

  /// The end of the line above the blank lines over [offset], so that the
  /// removed function takes its blank line with it.
  int _lineStartBefore(int offset) {
    final content = unitResult.content;
    var start = offset;
    while (start > 0 && (content[start - 1] == '\n' || content[start - 1] == ' ')) {
      start--;
    }
    return start;
  }

  static bool _hasReturn(FunctionBody body) {
    final finder = _ReturnFinder();
    body.accept(finder);
    return finder.isFound;
  }
}

/// The uses of a function in a file.
final class _Uses extends RecursiveAstVisitor<void> {
  final Element target;
  final List<SimpleIdentifier> found = <SimpleIdentifier>[];

  _Uses(this.target);

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (!node.inDeclarationContext() && node.element == target) {
      found.add(node);
    }
  }
}

/// Finds a `return` outside the functions a body declares.
final class _ReturnFinder extends RecursiveAstVisitor<void> {
  bool isFound = false;

  @override
  void visitReturnStatement(ReturnStatement node) => isFound = true;

  @override
  void visitFunctionExpression(FunctionExpression node) {}
}
