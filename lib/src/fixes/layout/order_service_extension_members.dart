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
import 'package:fiber_services_lints/src/analysis/layout/member_source.dart';
import 'package:fiber_services_lints/src/analysis/services/extension_order.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_extension.dart';

/// The quick fix of `service_extension_member_order`: writes the helpers of
/// the extension again in the order the class first calls them, depth
/// first, the helpers it never calls last, with their comments.
final class OrderServiceExtensionMembers extends ResolvedCorrectionProducer {
  /// The fix kind.
  static const kind = FixKind(
    'fiber.fix.orderServiceExtensionMembers',
    DartFixKindPriority.standard,
    'Order the helpers as the service calls them',
  );

  /// The fix for the diagnostic of [context].
  OrderServiceExtensionMembers({required super.context});

  @override
  CorrectionApplicability get applicability => CorrectionApplicability.singleLocation;

  @override
  FixKind get fixKind => kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final extension = node.thisOrAncestorOfType<ExtensionDeclaration>();
    final service = ServiceDeclaration.inUnit(unitResult.unit)
        .where((service) => ServiceExtension(service: service, unit: unitResult.unit, content: '').below == extension);
    final order = service.isEmpty
        ? null
        : ExtensionOrder.of(ServiceExtension(service: service.first, unit: unitResult.unit, content: ''));
    final body = extension?.body;
    if (order == null || order.misplaced.isEmpty || body is! BlockClassBody) return;
    final source = MemberSource(unitResult.content);
    final others = body.members.where((member) => member is! MethodDeclaration);
    final text = <ClassMember>[...others, ...order.ordered].map(source.textOf).join('\n\n');
    final start = source.startOf(body.members.first);
    final end = body.members.last.end;
    await builder.addDartFileEdit(file, (builder) {
      builder.addSimpleReplacement(SourceRange(start, end - start), text);
    });
  }
}
