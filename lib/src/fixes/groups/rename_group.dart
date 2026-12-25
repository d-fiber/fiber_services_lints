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
import 'package:fiber_lint/fiber_lint.dart';
import 'package:fiber_services_lints/src/analysis/groups/service_group.dart';
import 'package:fiber_services_lints/src/analysis/uses/class_names_in_file.dart';

/// A quick fix that names the group of a file of services after its
/// service, with its uses in the same file, and gives it the tag of the
/// service: each kind of group gives [groupOf].
abstract class RenameGroup extends AutomaticFix with FileEdits {
  /// The fix of kind [fixKind] for the diagnostic of [context].
  RenameGroup({required super.context, required super.fixKind});

  /// The group of [unit] this fix renames, or null when it has none.
  ServiceGroup? groupOf(CompilationUnit unit);

  @override
  List<TextEdit> get edits {
    final unit = unitResult.unit;
    final group = groupOf(unit);
    if (group == null || (group.isNamed && group.isTagged)) return const <TextEdit>[];
    final isNameTaken =
        !group.isNamed && unit.declarations.any((member) => member.declaredFragment?.element.name == group.name);
    if (isNameTaken) return const <TextEdit>[];
    final literal = group.tagLiteral;
    return <TextEdit>[
      if (!group.isNamed)
        for (final range in ClassNamesInFile.of(unit: unit, declaration: group.group))
          Replacement(range: range, text: group.name),
      if (!group.isTagged && literal != null)
        Replacement(range: SourceRange(literal.offset, literal.length), text: "'${group.tag}'"),
    ];
  }
}
