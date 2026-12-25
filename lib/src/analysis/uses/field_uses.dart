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

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/source/source_range.dart';
import 'package:fiber_lint/fiber_lint.dart';

/// The uses of a field of a service in its file, and what changes in them
/// when a fix makes the field nullable, as `_xSub` and `_xTimer` are.
///
/// ```dart
/// for (final use in FieldUses.of(unit: unit, field: element)) {
///   FieldUses.plainAccessAfter(use); // the `.` of `_xTimer.cancel()`, which becomes `?.`
/// }
/// ```
abstract final class FieldUses {
  /// The reads and writes of [field] in [unit].
  static List<SimpleIdentifier> of({required CompilationUnit unit, required Element field}) {
    final uses = _Uses(field);
    unit.accept(uses);
    return uses.found;
  }

  /// The `.` of `_xSub.cancel()` or `_xTimer.cancel()`, which becomes `?.` once the field is
  /// nullable, or null when [use] is not read that way.
  static Token? plainAccessAfter(SimpleIdentifier use) {
    final parent = use.parent;
    final operator = switch (parent) {
      MethodInvocation(:final target, :final operator) when target == use => operator,
      PropertyAccess(:final target, :final operator) when target == use => operator,
      PrefixedIdentifier(:final prefix, :final period) when prefix == use => period,
      _ => null,
    };
    return operator?.type == TokenType.PERIOD ? operator : null;
  }

  /// The edits that read [use] once its field is nullable: `?.` in place of
  /// its plain `.`, and `async` on the arrow body that returns it as a
  /// `Future`; none when [use] is not read that way.
  static List<TextEdit> nullableAccessOf(SimpleIdentifier use) {
    final operator = plainAccessAfter(use);
    if (operator == null) return const <TextEdit>[];
    final arrow = futureArrowOf(use.parent);
    return <TextEdit>[
      Replacement(range: SourceRange(operator.offset, operator.length), text: '?.'),
      if (arrow != null) Insertion(offset: arrow.functionDefinition.offset, text: 'async '),
    ];
  }

  /// The arrow body that returns [access] as a non-nullable `Future`, which
  /// becomes `async` so that `_xSub?.cancel()` still fits it.
  static ExpressionFunctionBody? futureArrowOf(AstNode? access) {
    final body = access?.parent;
    if (body is! ExpressionFunctionBody || body.isAsynchronous || body.expression != access) return null;
    final returned = switch (body.parent) {
      MethodDeclaration(:final returnType) => returnType,
      FunctionExpression(:final parent) when parent is FunctionDeclaration => parent.returnType,
      _ => null,
    };
    final type = returned?.type;
    final isFuture = type != null && type.isDartAsyncFuture && returned?.question == null;
    return isFuture ? body : null;
  }
}

/// The uses of a field in a file, read and written.
final class _Uses extends RecursiveAstVisitor<void> {
  final Element target;
  final List<SimpleIdentifier> found = <SimpleIdentifier>[];

  _Uses(this.target);

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (node.inDeclarationContext()) return;
    final parent = node.parent;
    final written = parent is AssignmentExpression && parent.leftHandSide == node ? parent.writeElement : null;
    final element = written ?? node.element;
    final variable = element is PropertyAccessorElement ? element.variable : element;
    if (variable == target) {
      found.add(node);
    }
  }
}
