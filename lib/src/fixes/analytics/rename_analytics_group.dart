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
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';
import 'package:fiber_services_lints/src/analysis/analytics/service_analytics_group.dart';
import 'package:fiber_services_lints/src/analysis/layout/class_names_in_file.dart';

/// The quick fix of `analytics_group_name`: names the group of analytics
/// events after the service of the file, with its uses in the same file,
/// and gives it the tag of the service.
///
/// ```dart
/// @Analytics(tag: 'checkout')              // becomes @Analytics(tag: 'payment')
/// abstract final class ShopAnalytics {}    // becomes abstract final class PaymentAnalytics {}
/// ```
///
/// The getter of the group on `analytika` and the names of its events
/// follow the tag: the build writes them again, and the uses of the old
/// getter, such as `analytika.checkout`, are renamed by hand.
final class RenameAnalyticsGroup extends ResolvedCorrectionProducer {
  /// The fix kind.
  static const kind = FixKind(
    'fiber.fix.renameAnalyticsGroup',
    DartFixKindPriority.standard,
    'Name the group of analytics events after its service',
  );

  /// The fix for the diagnostic of [context].
  RenameAnalyticsGroup({required super.context});

  @override
  CorrectionApplicability get applicability => CorrectionApplicability.automatically;

  @override
  FixKind get fixKind => kind;

  @override
  FixKind get multiFixKind => kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final unit = unitResult.unit;
    final group = ServiceAnalyticsGroup.of(unit);
    if (group == null || (group.isNamed && group.isTagged)) return;
    final isNameTaken =
        !group.isNamed && unit.declarations.any((member) => member.declaredFragment?.element.name == group.name);
    if (isNameTaken) return;
    final literal = group.tagLiteral;
    await builder.addDartFileEdit(file, (builder) {
      if (!group.isNamed) {
        for (final range in ClassNamesInFile.of(unit: unit, declaration: group.group)) {
          builder.addSimpleReplacement(range, group.name);
        }
      }
      if (!group.isTagged && literal != null) {
        builder.addSimpleReplacement(SourceRange(literal.offset, literal.length), "'${group.tag}'");
      }
    });
  }
}
