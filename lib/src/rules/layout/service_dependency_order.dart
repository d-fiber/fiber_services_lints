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
import 'package:fiber_services_lints/src/analysis/services/dependency_order.dart';
import 'package:fiber_services_lints/src/analysis/services/implementation_members.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on a dependency of a service written below one whose type
/// comes after its own: the fields its constructor sets, and the
/// parameters of the constructor that set them, are sorted by the name of
/// their type. Two services that need the same services then list them
/// alike, and a new one has a single place to go.
///
/// Bad:
///
/// ```dart
/// @Service()
/// final class SyncServiceImpl extends ServiceImpl implements SyncService {
///   final TaskService _task;
///
///   final ClockService _clock;
///
///   SyncServiceImpl({required this._task, required this._clock});
/// }
/// ```
///
/// Good:
///
/// ```dart
/// @Service()
/// final class SyncServiceImpl extends ServiceImpl implements SyncService {
///   final ClockService _clock;
///
///   final TaskService _task;
///
///   SyncServiceImpl({required this._clock, required this._task});
/// }
/// ```
///
/// The builder passes each service by its type, so the order of the
/// parameters changes nothing at run time. The positional and the named
/// parameters are sorted apart. The quick fix sorts the fields and the
/// parameters, with their comments.
final class ServiceDependencyOrder extends AnalysisRule {
  /// The diagnostic: `{0}` is the dependency, `{1}` its type, `{2}` the
  /// dependency it goes above, `{3}` the type of that one.
  static const LintCode code = LintCode(
    'service_dependency_order',
    "'{0}' is a '{1}', so it comes above '{2}', a '{3}'.",
    correctionMessage:
        'Sort the fields the constructor sets, and the parameters that set them, by the name of their type.',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServiceDependencyOrder()
    : super(
        name: 'service_dependency_order',
        description:
            'A service sorts the fields its constructor sets, and the parameters that set them, by the name of '
            'their type.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the dependencies that break [ServiceDependencyOrder].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceDependencyOrder rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final service in ServiceDeclaration.inUnit(node)) {
      final members = ImplementationMembers.of(service: service, unit: node);
      if (members == null) continue;
      for (final misplaced in DependencyOrder.misplacedIn(members)) {
        rule.reportAtToken(
          misplaced.name,
          arguments: <Object>[misplaced.name.lexeme, misplaced.type, misplaced.above, misplaced.aboveType],
        );
      }
    }
  }
}
