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

import 'package:analysis_server_plugin/edit/dart/dart_fix_kind_priority.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';
import 'package:fiber_lint/rule_kit.dart';
import 'package:fiber_services_lints/src/analysis/database/database_name.dart';

/// The quick fix of `table_name_format`: writes the name in snake_case.
///
/// A table or a column whose old name the devices may hold keeps it, so
/// the next version renames it and keeps its rows:
///
/// ```dart
/// @Table(name: 'book__tags')                              // before
/// @Table(name: 'book_tags', renamedFrom: 'book__tags')    // after
///
/// @ColumnName('_title')                                   // before
/// @ColumnName('title')
/// @RenamedFrom('_title')                                  // after
/// ```
///
/// A view holds no rows, and a name the build never accepted, such as
/// `bookTags`, names nothing on a device: the name is only rewritten. A
/// table or a column already renamed once is left for the developer.
final class WriteTableNameInSnakeCase extends AutomaticFix with FileEdits {
  /// The fix kind.
  static const kind = FixKind(
    'fiber.fix.writeTableNameInSnakeCase',
    DartFixKindPriority.standard,
    'Write the name in snake_case',
  );

  /// The fix for the diagnostic of [context].
  WriteTableNameInSnakeCase({required super.context}) : super(fixKind: kind);

  @override
  List<TextEdit> get edits {
    final meta = node.thisOrAncestorOfType<Annotation>();
    final written = meta == null ? null : DatabaseName.of(meta);
    if (written == null || written.literal != node) return const <TextEdit>[];
    final old = written.literal.value;
    final fixed = TextName(TextName(old).snakeCase);
    if (!fixed.isValid || fixed.text == old) return const <TextEdit>[];
    final isOldNameKept = written.isMaybeStored;
    if (isOldNameKept && written.isRenamedAlready) return const <TextEdit>[];
    return <TextEdit>[
      Replacement(range: SourceRange(written.literal.offset, written.literal.length), text: "'${fixed.text}'"),
      if (isOldNameKept) ?written.keepingOldName(old: old, content: unitResult.content),
    ];
  }
}
