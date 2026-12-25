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

/// What the rules and fixes read alike in an expression: what it is once
/// its `await` and parentheses are taken off, the name it starts from, and
/// whether it is the target an assignment writes.
///
/// ```dart
/// Expressions.unwrapped(node); // `_tasks.load()` for `await (_tasks.load())`
/// Expressions.rootNameOf(node); // '_items' for `_items.value[index]`
/// ```
abstract final class Expressions {
  /// [expression] without the `await` and the parentheses around it.
  static Expression unwrapped(Expression expression) => switch (expression) {
    AwaitExpression(:final expression) => unwrapped(expression),
    ParenthesizedExpression(:final expression) => unwrapped(expression),
    _ => expression,
  };

  /// The name [expression] starts from, `_items` for
  /// `_items.value[index]`.
  static String? rootNameOf(Expression? expression) => switch (expression) {
    SimpleIdentifier(:final name) => name,
    PrefixedIdentifier(:final prefix) => prefix.name,
    PropertyAccess(:final target) => rootNameOf(target),
    MethodInvocation(:final target?) => rootNameOf(target),
    MethodInvocation(:final methodName) => methodName.name,
    IndexExpression(:final target) => rootNameOf(target),
    CascadeExpression(:final target) => rootNameOf(target),
    ParenthesizedExpression(:final expression) => rootNameOf(expression),
    AwaitExpression(:final expression) => rootNameOf(expression),
    InstanceCreationExpression(:final constructorName) => constructorName.type.name.lexeme,
    _ => null,
  };

  /// Whether [node] is what [parent] writes: the left side of an
  /// assignment, or the operand of `++` or `--`.
  static bool isTargetOf({required SimpleIdentifier node, required CompoundAssignmentExpression parent}) =>
      switch (parent) {
        AssignmentExpression(:final leftHandSide) => leftHandSide == node,
        PrefixExpression(:final operand) => operand == node,
        PostfixExpression(:final operand) => operand == node,
        _ => false,
      };
}
