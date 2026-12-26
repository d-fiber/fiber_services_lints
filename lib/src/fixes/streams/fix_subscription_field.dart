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
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_extension.dart';
import 'package:fiber_services_lints/src/analysis/streams/subscription_field.dart';
import 'package:fiber_services_lints/src/analysis/text/member_source.dart';
import 'package:fiber_services_lints/src/analysis/uses/field_uses.dart';

/// The quick fix of `service_stream_subscription_field` on a field: renames
/// it `_<what>Sub` with its uses, makes it nullable, drops `late` and
/// `final`, and moves it to the bottom of the class.
///
/// ```dart
/// late StreamSubscription<NetworkState> _networkChanges;
///
/// // becomes, at the bottom of the class
///
/// StreamSubscription<NetworkState>? _networkSub;
/// ```
///
/// A declaration of several fields is left alone.
final class FixSubscriptionField extends SingleLocationFix with FileEdits {
  /// The fix kind.
  static const kind = FixKind(
    'fiber.fix.fixSubscriptionField',
    DartFixKindPriority.standard,
    "Declare it 'StreamSubscription<T>? _<what>Sub' at the bottom of the class",
  );

  /// The fix for the diagnostic of [context].
  FixSubscriptionField({required super.context}) : super(fixKind: kind);

  @override
  List<TextEdit> get edits {
    final variable = node.thisOrAncestorOfType<VariableDeclaration>();
    final declaration = node.thisOrAncestorOfType<ClassDeclaration>();
    final service = declaration == null ? null : ServiceDeclaration.of(declaration);
    final body = declaration?.body;
    if (variable == null || service == null || body is! BlockClassBody) return const <TextEdit>[];
    final unit = unitResult.unit;
    final field = SubscriptionField.of(
      service: service,
      unit: unit,
    ).where((entry) => entry.variable == variable).firstOrNull;
    final element = variable.declaredFragment?.element;
    if (field == null || element == null || field.declaration.fields.variables.length != 1) return const <TextEdit>[];
    final content = unitResult.content;
    final name = field.expectedName == variable.name.lexeme
        ? field.expectedName
        : ServiceExtension(service: service, unit: unit, content: content).freeName(base: field.expectedName);
    if (name == null) return const <TextEdit>[];
    final type = field.declaration.fields.type;
    final typeText = type == null ? element.type.getDisplayString() : type.toSource();
    final isMadeNullable = !typeText.endsWith('?');
    final nullable = isMadeNullable ? '$typeText?' : typeText;
    final source = MemberSource(content);
    final declarationStart = field.declaration.firstTokenAfterCommentAndMetadata.offset;
    final comment = content.substring(source.startOf(field.declaration), declarationStart);
    final members = body.members;
    final index = members.indexOf(field.declaration);
    final isLast = members.skip(index + 1).every((member) => member is FieldDeclaration && _isSubscription(member));
    final renames = <TextEdit>[
      for (final use in FieldUses.of(unit: unit, field: element)) ...<TextEdit>[
        Replacement(range: SourceRange(use.offset, use.length), text: name),
        if (isMadeNullable) ...FieldUses.nullableAccessOf(use),
      ],
    ];
    if (isLast) {
      return <TextEdit>[
        ...renames,
        Replacement.between(offset: declarationStart, end: field.declaration.end, text: '$nullable $name;'),
      ];
    }
    final start = index > 0 ? members[index - 1].end : source.startOf(field.declaration);
    final end = index > 0 ? field.declaration.end : source.startOf(members[index + 1]);
    return <TextEdit>[
      ...renames,
      Deletion(SourceRange(start, end - start)),
      Insertion(offset: body.rightBracket.offset, text: '\n$comment$nullable $name;\n'),
    ];
  }

  static bool _isSubscription(FieldDeclaration member) => member.fields.variables.every((variable) {
    final type = variable.declaredFragment?.element.type;
    return type != null && type.element?.name == 'StreamSubscription';
  });
}
