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
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_dart.dart';

/// Moves a declaration of a file, with its comments and annotations, above
/// another one, and leaves one blank line between them: what the quick fixes
/// that reorder a file of services write.
///
/// ```dart
/// await builder.addDartFileEdit(file, (builder) {
///   DeclarationMove(unit: unit, content: content).moveAbove(moved: contract, target: service, builder: builder);
/// });
/// ```
final class DeclarationMove {
  /// The file whose declarations move.
  final CompilationUnit unit;

  /// The text of [unit].
  final String content;

  /// A move in [unit], whose text is [content].
  const DeclarationMove({required this.unit, required this.content});

  /// Writes in [builder] the edits that move [moved] above [target], or
  /// nothing when [moved] is already above it.
  void moveAbove({
    required CompilationUnitMember moved,
    required CompilationUnitMember target,
    required DartFileEditBuilder builder,
  }) {
    final declarations = unit.declarations;
    final index = declarations.indexOf(moved);
    if (index < 1 || moved.offset < target.offset) return;
    final start = declarations[index - 1].end;
    final text = content.substring(moved.offset, moved.end);
    builder
      ..addSimpleInsertion(target.offset, '$text\n\n')
      ..addDeletion(SourceRange(start, moved.end - start));
  }
}
