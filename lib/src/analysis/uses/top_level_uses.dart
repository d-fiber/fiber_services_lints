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

/// Where a file reads its top-level variables and its enums, so that a
/// rule finds the uses of one in another file, and a fix renames it.
///
/// ```dart
/// TopLevelUses.tokensOf(element: element, unit: unit); // its name and every use, in the file
/// TopLevelUses.usesIn(unit); // each use of a top-level variable or an enum
/// ```
abstract final class TopLevelUses {
  /// The tokens of [unit] that name [element]: its declaration and its uses.
  static List<Token> tokensOf({required Element element, required CompilationUnit unit}) {
    final finder = _Finder(element);
    unit.accept(finder);
    return finder.tokens;
  }

  /// Every use in [unit] of a top-level variable or an enum, with what it
  /// reads.
  static Map<AstNode, Element> usesIn(CompilationUnit unit) {
    final finder = _Finder(null);
    unit.accept(finder);
    return finder.uses;
  }
}

/// Finds the tokens that name one element, or every top-level use.
final class _Finder extends RecursiveAstVisitor<void> {
  final Element? target;
  final List<Token> tokens = <Token>[];
  final Map<AstNode, Element> uses = <AstNode, Element>{};

  _Finder(this.target);

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    final element = node.element;
    final read = element is PropertyAccessorElement ? element.variable : element;
    if (read is TopLevelVariableElement || read is EnumElement) _add(node: node, token: node.token, element: read);
  }

  @override
  void visitNamedType(NamedType node) {
    final element = node.element;
    if (element is EnumElement) _add(node: node, token: node.name, element: element);
    super.visitNamedType(node);
  }

  @override
  void visitVariableDeclaration(VariableDeclaration node) {
    final element = node.declaredFragment?.element;
    if (element is TopLevelVariableElement && element == target) tokens.add(node.name);
    super.visitVariableDeclaration(node);
  }

  @override
  void visitEnumDeclaration(EnumDeclaration node) {
    if (node.declaredFragment?.element == target) tokens.add(node.namePart.typeName);
    super.visitEnumDeclaration(node);
  }

  void _add({required AstNode node, required Token token, required Element? element}) {
    if (element == null) return;
    if (target == null) {
      uses[node] = element;
    } else if (element == target) {
      tokens.add(token);
    }
  }
}
