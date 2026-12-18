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
import 'package:fiber_services_lints/src/analysis/services/service_scope.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on a static field of a service that is not a private
/// `static const`: a static field outlives the service, is shared by every
/// instance, those of the tests included, and nothing can follow its
/// changes, and a public one lets any code change the service past its
/// contract.
///
/// Bad:
///
/// ```dart
/// @Service()
/// final class FeatureFlagServiceImpl extends ServiceImpl implements FeatureFlagService {
///   static final Map<String, bool> _overrides = <String, bool>{};
///   static int fetchCount = 0;
/// }
/// ```
///
/// Good:
///
/// ```dart
/// @Service()
/// final class FeatureFlagServiceImpl extends ServiceImpl implements FeatureFlagService {
///   static const Duration _refreshEvery = Duration(minutes: 5);
///
///   final ObservableMap<String, bool> _overrides = ObservableMap<String, bool>();
/// }
/// ```
///
/// The implementation and the extensions on it are read.
final class ServiceNoStaticState extends AnalysisRule {
  /// The diagnostic: `{0}` is the field, `{1}` the service, `{2}` what it
  /// is.
  static const LintCode code = LintCode(
    'service_no_static_state',
    "'{0}' is a static field of '{1}' that is {2}: static state outlives the service, is shared by every instance "
        'and test, and nothing can follow it.',
    correctionMessage:
        "Make '{0}' a field of the instance, an observable when it changes, or a private 'static const' when it "
        'never does.',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServiceNoStaticState()
    : super(name: 'service_no_static_state', description: 'A static field of a service is a private const.');

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the fields that break [ServiceNoStaticState].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceNoStaticState rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final scope in ServiceScope.inUnit(node)) {
      for (final member in scope.allMembers) {
        if (member is! FieldDeclaration || !member.isStatic) continue;
        final isConst = member.fields.isConst;
        for (final variable in member.fields.variables) {
          final isPrivate = variable.name.lexeme.startsWith('_');
          if (isConst && isPrivate) continue;
          final change = isConst ? null : (member.fields.isFinal ? 'not const' : 'mutable');
          final what = <String>[if (!isPrivate) 'public', ?change].join(' and ');
          rule.reportAtToken(variable.name, arguments: <Object>[variable.name.lexeme, scope.service.name.lexeme, what]);
        }
      }
    }
  }
}
