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
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';
import 'package:fiber_services_lints/src/analysis/layout/top_level_uses.dart';

/// The quick fix of `service_private_constants` and
/// `service_enum_in_its_file`: makes a public top-level variable private,
/// or a private enum public, and renames its uses in the file.
///
/// ```dart
/// const double earthRadiusMeters = 6371000;
/// enum _FlagSource { server, override }
///
/// // become
///
/// const double _earthRadiusMeters = 6371000;
/// enum FlagSource { server, override }
/// ```
///
/// It is offered on the declaration only, and not when the new name is
/// taken in the library, nor in a library of several files, whose other
/// parts it does not rename.
final class ToggleTopLevelPrivacy extends ResolvedCorrectionProducer {
  /// The fix kind.
  static const kind = FixKind(
    'fiber.fix.toggleTopLevelPrivacy',
    DartFixKindPriority.standard,
    "Rename it '{0}' in the file",
  );

  String _name = '';

  /// The fix for the diagnostic of [context].
  ToggleTopLevelPrivacy({required super.context});

  @override
  CorrectionApplicability get applicability => CorrectionApplicability.singleLocation;

  @override
  FixKind get fixKind => kind;

  @override
  List<String> get fixArguments => <String>[_name];

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final declaration = node.thisOrAncestorMatching(
      (entry) => entry is VariableDeclaration || entry is EnumDeclaration,
    );
    final Element? element = switch (declaration) {
      VariableDeclaration(:final declaredFragment) => declaredFragment?.element,
      EnumDeclaration(:final declaredFragment) => declaredFragment?.element,
      _ => null,
    };
    final name = element?.name;
    if (element == null || name == null || element.enclosingElement is! LibraryElement) return;
    final renamed = name.startsWith('_') ? name.replaceFirst(RegExp('^_+'), '') : '_$name';
    final library = element.library;
    final hasParts = (library?.fragments.length ?? 0) > 1;
    if (library == null || hasParts || _isTaken(library: library, name: renamed)) return;
    _name = renamed;
    final tokens = TopLevelUses.tokensOf(element: element, unit: unitResult.unit);
    await builder.addDartFileEdit(file, (builder) {
      for (final token in tokens) {
        builder.addSimpleReplacement(SourceRange(token.offset, token.length), renamed);
      }
    });
  }

  static bool _isTaken({required LibraryElement library, required String name}) => <Element>[
    ...library.topLevelVariables,
    ...library.enums,
    ...library.classes,
    ...library.topLevelFunctions,
    ...library.extensions,
    ...library.mixins,
    ...library.typeAliases,
  ].any((element) => element.name == name);
}
