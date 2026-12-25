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

/// Where a class is named in a file: its declaration, its types, its static
/// members and the names of its constructors, so a quick fix renames it in
/// the whole file at once.
///
/// ```dart
/// for (final range in ClassNamesInFile.of(unit: unit, declaration: declaration)) {
///   builder.addSimpleReplacement(range, 'ClockServiceImpl');
/// }
/// ```
///
/// A use in another file is not found: it is renamed by hand.
abstract final class ClassNamesInFile {
  /// The ranges of the name of the class of [declaration] in [unit], each
  /// once, its declaration first.
  static List<SourceRange> of({required CompilationUnit unit, required ClassDeclaration declaration}) {
    final element = declaration.declaredFragment?.element;
    final name = declaration.namePart.typeName;
    final uses = _Uses(element);
    if (element != null) {
      unit.accept(uses);
    }
    final ranges = <SourceRange>[_rangeOf(name)];
    for (final token in uses.tokens) {
      if (!ranges.any((range) => range.offset == token.offset)) {
        ranges.add(_rangeOf(token));
      }
    }
    return ranges;
  }

  static SourceRange _rangeOf(Token token) => SourceRange(token.offset, token.length);
}

/// The names that refer to a class in a file.
final class _Uses extends RecursiveAstVisitor<void> {
  final Element? type;
  final List<Token> tokens = <Token>[];

  _Uses(this.type);

  @override
  void visitNamedType(NamedType node) {
    if (node.element == type) {
      tokens.add(node.name);
    }
    super.visitNamedType(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (node.element == type) {
      tokens.add(node.token);
    }
    super.visitSimpleIdentifier(node);
  }

  @override
  void visitConstructorDeclaration(ConstructorDeclaration node) {
    final name = node.typeName;
    if (name != null && node.declaredFragment?.element.enclosingElement == type) {
      tokens.add(name.token);
    }
    super.visitConstructorDeclaration(node);
  }
}
