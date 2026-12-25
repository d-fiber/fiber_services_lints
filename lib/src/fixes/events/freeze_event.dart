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
import 'package:fiber_lint/fiber_lint.dart';
import 'package:fiber_services_lints/src/analysis/events/event_declaration.dart';
import 'package:fiber_services_lints/src/rules/events/event_field_type.dart';

/// The quick fix of `event_field_type`: makes a field of an event `final`,
/// or its constructor `const` when it has no body and every field is
/// `final` without a value.
///
/// ```dart
/// String orderId; // becomes final String orderId;
/// PaymentSucceeded({required this.orderId}); // becomes const PaymentSucceeded(...)
/// ```
final class FreezeEvent extends AutomaticFix with FileEdits {
  /// The fix kind.
  static const kind = FixKind('fiber.fix.freezeEvent', DartFixKindPriority.standard, 'Make the event final and const');

  /// The fix for the diagnostic of [context].
  FreezeEvent({required super.context}) : super(fixKind: kind);

  @override
  List<TextEdit> get edits {
    final declaration = node.thisOrAncestorOfType<ClassDeclaration>();
    final event = declaration == null ? null : EventDeclaration.of(declaration);
    if (event == null) return const <TextEdit>[];
    final field = node.thisOrAncestorOfType<FieldDeclaration>();
    if (field != null) {
      final keyword = field.fields.keyword;
      return <TextEdit>[
        if (keyword != null)
          Replacement(range: SourceRange(keyword.offset, keyword.length), text: 'final')
        else
          Insertion(offset: field.fields.offset, text: 'final '),
      ];
    }
    if (EventFieldType.mutableFieldsOf(event).isNotEmpty || _hasValues(event)) return const <TextEdit>[];
    final constructor = event.node.body.members
        .whereType<ConstructorDeclaration>()
        .where(
          (constructor) =>
              constructor.factoryKeyword == null &&
              constructor.body is EmptyFunctionBody &&
              constructor.initializers.isEmpty,
        )
        .firstOrNull;
    if (constructor == null) return const <TextEdit>[];
    return <TextEdit>[Insertion(offset: constructor.firstTokenAfterCommentAndMetadata.offset, text: 'const ')];
  }

  static bool _hasValues(EventDeclaration event) => event.node.body.members.whereType<FieldDeclaration>().any(
    (field) => !field.isStatic && field.fields.variables.any((variable) => variable.initializer != null),
  );
}
