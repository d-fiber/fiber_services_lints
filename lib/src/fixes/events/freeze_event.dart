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
import 'package:fiber_services_lints/src/analysis/services/event_declaration.dart';
import 'package:fiber_services_lints/src/rules/events/event_field_type.dart';

/// The quick fix of `event_field_type`: makes a field of an event `final`,
/// or its constructor `const` when it has no body and every field is
/// `final` without a value.
///
/// ```dart
/// String orderId; // becomes final String orderId;
/// PaymentSucceeded({required this.orderId}); // becomes const PaymentSucceeded(...)
/// ```
final class FreezeEvent extends ResolvedCorrectionProducer {
  /// The fix kind.
  static const kind = FixKind('fiber.fix.freezeEvent', DartFixKindPriority.standard, 'Make the event final and const');

  /// The fix for the diagnostic of [context].
  FreezeEvent({required super.context});

  @override
  CorrectionApplicability get applicability => CorrectionApplicability.automatically;

  @override
  FixKind get fixKind => kind;

  @override
  FixKind get multiFixKind => kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final declaration = node.thisOrAncestorOfType<ClassDeclaration>();
    final event = declaration == null ? null : EventDeclaration.of(declaration);
    if (event == null) return;
    final field = node.thisOrAncestorOfType<FieldDeclaration>();
    if (field != null) {
      final keyword = field.fields.keyword;
      await builder.addDartFileEdit(file, (builder) {
        if (keyword != null) {
          builder.addSimpleReplacement(SourceRange(keyword.offset, keyword.length), 'final');
        } else {
          builder.addSimpleInsertion(field.fields.offset, 'final ');
        }
      });
      return;
    }
    if (EventFieldType.mutableFieldsOf(event).isNotEmpty || _hasValues(event)) return;
    final constructor = event.node.body.members
        .whereType<ConstructorDeclaration>()
        .where(
          (constructor) =>
              constructor.factoryKeyword == null &&
              constructor.body is EmptyFunctionBody &&
              constructor.initializers.isEmpty,
        )
        .firstOrNull;
    if (constructor == null) return;
    await builder.addDartFileEdit(
      file,
      (builder) => builder.addSimpleInsertion(constructor.firstTokenAfterCommentAndMetadata.offset, 'const '),
    );
  }

  static bool _hasValues(EventDeclaration event) => event.node.body.members.whereType<FieldDeclaration>().any(
    (field) => !field.isStatic && field.fields.variables.any((variable) => variable.initializer != null),
  );
}
