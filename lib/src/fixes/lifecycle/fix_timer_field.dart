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
import 'package:fiber_services_lints/src/analysis/services/field_uses.dart';
import 'package:fiber_services_lints/src/analysis/services/implementation_members.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_extension.dart';
import 'package:fiber_services_lints/src/rules/lifecycle/service_timer_field.dart';

/// The quick fix of `service_timer_field`: renames the field `_<what>Timer`
/// with its uses, makes it nullable, and drops `late` and `final`.
///
/// ```dart
/// late Timer _expiry;
///
/// // becomes
///
/// Timer? _expiryTimer;
/// ```
///
/// A declaration of several fields is left alone. `service_impl_member_order`
/// moves the field to the bottom of the class.
final class FixTimerField extends ResolvedCorrectionProducer {
  /// The fix kind.
  static const kind = FixKind(
    'fiber.fix.fixTimerField',
    DartFixKindPriority.standard,
    "Declare it 'Timer? _<what>Timer'",
  );

  /// The fix for the diagnostic of [context].
  FixTimerField({required super.context});

  @override
  CorrectionApplicability get applicability => CorrectionApplicability.automatically;

  @override
  FixKind get fixKind => kind;

  @override
  FixKind get multiFixKind => kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final variable = node.thisOrAncestorOfType<VariableDeclaration>();
    final field = variable?.thisOrAncestorOfType<FieldDeclaration>();
    final declaration = node.thisOrAncestorOfType<ClassDeclaration>();
    final service = declaration == null ? null : ServiceDeclaration.of(declaration);
    final element = variable?.declaredFragment?.element;
    if (variable == null || field == null || service == null || element == null) return;
    if (field.fields.variables.length != 1) return;
    final unit = unitResult.unit;
    final members = ImplementationMembers.of(service: service, unit: unit);
    if (members == null || !members.isTimer(field)) return;
    final content = unitResult.content;
    final current = variable.name.lexeme;
    final expected = ServiceTimerField.expectedNameOf(name: current, service: service.name.lexeme);
    final name = expected == current
        ? expected
        : ServiceExtension(service: service, unit: unit, content: content).freeName(expected);
    if (name == null || !ServiceTimerField.namePattern.hasMatch(name)) return;
    final type = field.fields.type;
    final typeText = type == null ? element.type.getDisplayString() : type.toSource();
    final isMadeNullable = !typeText.endsWith('?');
    final nullable = isMadeNullable ? '$typeText?' : typeText;
    final initializer = variable.initializer;
    final initial = initializer == null ? '' : ' = ${content.substring(initializer.offset, initializer.end)}';
    final start = field.firstTokenAfterCommentAndMetadata.offset;
    final uses = FieldUses.of(unit: unit, field: element);
    await builder.addDartFileEdit(file, (builder) {
      for (final use in uses) {
        final operator = isMadeNullable ? FieldUses.plainAccessAfter(use) : null;
        builder.addSimpleReplacement(SourceRange(use.offset, use.length), name);
        if (operator != null) {
          builder.addSimpleReplacement(SourceRange(operator.offset, operator.length), '?.');
          final arrow = FieldUses.futureArrowOf(use.parent);
          if (arrow != null) builder.addSimpleInsertion(arrow.functionDefinition.offset, 'async ');
        }
      }
      builder.addSimpleReplacement(SourceRange(start, field.end - start), '$nullable $name$initial;');
    });
  }
}
