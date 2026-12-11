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

import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';
import 'package:fiber_services_lints/src/analysis/services/service_names.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on a service of `lib/src/` whose file is not named after it:
/// the file of a service is the name it is read as, in snake case, so it
/// always ends with `_service.dart` and is found from the name alone.
///
/// Bad:
///
/// ```dart
/// // lib/src/clock/system_clock.dart
/// abstract interface class ClockService {
///   DateTime now();
/// }
///
/// @Service(isInternal: true)
/// final class ClockServiceImpl extends ServiceImpl implements ClockService {}
/// ```
///
/// Good: the same code in `lib/src/clock/clock_service.dart`.
///
/// The file is named after the contract, `ClockService`, not after its
/// implementation, and a service read as itself, such as
/// `AnalyticsService extends ServiceImpl`, after its own name. A name
/// without `Service`, which `service_name_suffix` reports, still asks for a
/// file that ends with `_service.dart`. The other files of `lib/src/`, the
/// models, errors, events and logs, are not concerned. There is no quick
/// fix: a quick fix cannot rename a file.
final class ServiceFileName extends AnalysisRule {
  /// The diagnostic: `{0}` is the name, `{1}` the file it belongs in.
  static const LintCode code = LintCode(
    'service_file_name',
    "'{0}' is the name a service is read as, so its file is named '{1}'.",
    correctionMessage: "Rename the file to '{1}', and update its imports: a quick fix cannot rename a file.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServiceFileName()
    : super(name: 'service_file_name', description: 'The file of a service is named after the name it is read as.');

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the names that break [ServiceFileName].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceFileName rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    final source = ServiceSource.of(node);
    if (source == null || !source.isInSrc) return;
    for (final name in ServiceNames.declaredIn(unit: node, source: source)) {
      final fileName = ServiceNames.fileNameOf(name.lexeme);
      if (fileName == source.fileName) continue;
      rule.reportAtToken(name, arguments: <Object>[name.lexeme, fileName]);
    }
  }
}
