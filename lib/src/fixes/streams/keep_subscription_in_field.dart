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
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';
import 'package:fiber_services_lints/src/analysis/layout/member_source.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_extension.dart';
import 'package:fiber_services_lints/src/rules/streams/service_stream_subscription_field.dart';

/// The quick fix of `service_stream_subscription_field` on a subscription
/// that can run again and is kept in no field: declares
/// `StreamSubscription<T>? _<what>Sub;` at the bottom of the class and
/// writes the subscription to it.
///
/// ```dart
/// void listenToPending() => _messages.pending.listen(onPending);
///
/// // becomes
///
/// void listenToPending() => _pendingSub = _messages.pending.listen(onPending);
///
/// StreamSubscription<int>? _pendingSub; // at the bottom of the class
/// ```
///
/// A subscription whose value is read, or a name already taken, is left
/// alone.
final class KeepSubscriptionInField extends ResolvedCorrectionProducer {
  /// The fix kind.
  static const kind = FixKind(
    'fiber.fix.keepSubscriptionInField',
    DartFixKindPriority.standard,
    "Keep the subscription in 'StreamSubscription<T>? _<what>Sub'",
  );

  /// The fix for the diagnostic of [context].
  KeepSubscriptionInField({required super.context});

  @override
  CorrectionApplicability get applicability => CorrectionApplicability.singleLocation;

  @override
  FixKind get fixKind => kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final invocation = node.thisOrAncestorOfType<MethodInvocation>();
    final declaration = node.thisOrAncestorOfType<ClassDeclaration>() ?? _serviceOfExtension();
    final service = declaration == null ? null : ServiceDeclaration.of(declaration);
    final body = declaration?.body;
    if (invocation == null || service == null || body is! BlockClassBody) return;
    final unit = unitResult.unit;
    final listen = ServiceStreamSubscriptionField.unkeptOf(
      service: service,
      unit: unit,
    ).where((entry) => entry.node == invocation).firstOrNull;
    final type = invocation.staticType;
    if (listen == null || type == null || !_isDiscarded(invocation)) return;
    final content = unitResult.content;
    final name = ServiceStreamSubscriptionField.fieldNameOf(listen);
    if (!ServiceExtension(service: service, unit: unit, content: content).isFree(name)) return;
    await builder.addDartFileEdit(file, (builder) {
      builder.importLibrary(Uri.parse('dart:async'));
      builder.addSimpleInsertion(invocation.offset, '$name = ');
      builder.addSimpleInsertion(
        MemberSource(content).lineStartOf(body.rightBracket.offset),
        '${body.members.isEmpty ? '' : '\n'}  ${type.getDisplayString()}? $name;\n',
      );
    });
  }

  /// The class of the service whose extension holds [node].
  ClassDeclaration? _serviceOfExtension() {
    final extension = node.thisOrAncestorOfType<ExtensionDeclaration>();
    final element = extension?.onClause?.extendedType.type?.element;
    for (final declaration in unitResult.unit.declarations) {
      if (declaration is ClassDeclaration && declaration.declaredFragment?.element == element) return declaration;
    }
    return null;
  }

  /// Whether nothing reads the value of [invocation]: it is a statement, or
  /// the arrow body of a method that returns `void`.
  static bool _isDiscarded(MethodInvocation invocation) {
    final parent = invocation.parent;
    if (parent is ExpressionStatement) return true;
    if (parent is! ExpressionFunctionBody) return false;
    final method = parent.parent;
    return method is MethodDeclaration && method.returnType?.toSource() == 'void';
  }
}
