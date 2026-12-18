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
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';
import 'package:fiber_services_lints/src/analysis/services/preference_keys.dart';
import 'package:fiber_services_lints/src/rules/shape/preference_key.dart';

/// The quick fix of `preference_key`: writes a literal key in snake_case,
/// `'auto_sync'` for `'autoSync'`, unless a preference of the package
/// already has that key.
final class WritePreferenceKey extends ResolvedCorrectionProducer {
  /// The fix kind.
  static const kind = FixKind(
    'fiber.fix.writePreferenceKey',
    DartFixKindPriority.standard,
    'Write the key in snake_case',
  );

  /// The fix for the diagnostic of [context].
  WritePreferenceKey({required super.context});

  @override
  CorrectionApplicability get applicability => CorrectionApplicability.automatically;

  @override
  FixKind get fixKind => kind;

  @override
  FixKind get multiFixKind => kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final key = node;
    if (key is! SimpleStringLiteral || PreferenceKeys.form.hasMatch(key.value)) return;
    final snake = PreferenceKeys.snakeCaseOf(key.value);
    if (snake == null || RegExp("['\"]${RegExp.escape(snake)}['\"]").hasMatch(unitResult.content)) return;
    final lib = PreferenceKey.libOf(unitResult.session.resourceProvider.getFile(file));
    if (lib != null && PreferenceKeys.inFolder(lib).declarationsOf(snake).isNotEmpty) return;
    final quote = key.isSingleQuoted ? "'" : '"';
    await builder.addDartFileEdit(
      file,
      (builder) => builder.addSimpleReplacement(SourceRange(key.offset, key.length), '$quote$snake$quote'),
    );
  }
}
