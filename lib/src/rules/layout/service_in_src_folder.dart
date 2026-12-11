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
import 'package:fiber_services_lints/src/analysis/layout/models_folder.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on a service or a contract declared under `lib/models/`: the
/// models are what the services exchange, and a service lives in
/// `lib/src/`, in the file named after its contract.
///
/// Bad:
///
/// ```dart
/// // lib/models/clock/clock_service.dart
/// abstract interface class ClockService {
///   DateTime now();
/// }
/// ```
///
/// Good:
///
/// ```dart
/// // lib/src/clock/clock_service.dart
/// abstract interface class ClockService {
///   DateTime now();
/// }
///
/// @Service(isInternal: true)
/// final class ClockServiceImpl extends ServiceImpl implements ClockService { ... }
/// ```
///
/// A class marked `@Service()` or extending `ServiceImpl` is reported, and
/// so is an abstract class whose name ends with `Service`, read as a
/// contract. There is no quick fix, since moving the class means creating
/// or merging a file and changing the imports of every file that reads it.
final class ServiceInSrcFolder extends AnalysisRule {
  /// The diagnostic: `{0}` is the service or the contract.
  static const LintCode code = LintCode(
    'service_in_src_folder',
    "'{0}' is a service, declared in '${ModelsFolder.path}': a service lives in 'lib/src/', and "
        "'${ModelsFolder.path}' holds only what the services exchange.",
    correctionMessage: "Move '{0}' to 'lib/src/', in the file named after its contract.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServiceInSrcFolder() : super(name: 'service_in_src_folder', description: "A service is declared in 'lib/src/'.");

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the services that break [ServiceInSrcFolder].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceInSrcFolder rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    final source = ServiceSource.of(node);
    if (source == null || !source.isInModels) return;
    for (final service in ModelsFolder.servicesIn(node)) {
      final name = service.namePart.typeName;
      rule.reportAtToken(name, arguments: <Object>[name.lexeme]);
    }
  }
}
