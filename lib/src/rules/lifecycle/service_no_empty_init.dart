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

/// A warning on an `init()` of a service that does nothing: `ServiceImpl`
/// already gives one, and an empty override makes a reader look for a
/// start that is not there.
///
/// Bad:
///
/// ```dart
/// @Service()
/// final class CountdownServiceImpl extends ServiceImpl implements CountdownService {
///   @override
///   Future<void> init() async {}
/// }
/// ```
///
/// Good:
///
/// ```dart
/// @Service()
/// final class CountdownServiceImpl extends ServiceImpl implements CountdownService {}
/// ```
///
/// The quick fix removes it.
final class ServiceNoEmptyInit extends AnalysisRule {
  /// The diagnostic: `{0}` is the service.
  static const LintCode code = LintCode(
    'service_no_empty_init',
    "The 'init()' of '{0}' does nothing: 'ServiceImpl' already gives one.",
    correctionMessage: 'Remove it.',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServiceNoEmptyInit()
    : super(name: 'service_no_empty_init', description: 'A service overrides init() to do something.');

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));

  /// The empty `init()` of the services of [unit].
  static List<MethodDeclaration> inUnit(CompilationUnit unit) => <MethodDeclaration>[
    if (ServiceSource.of(unit) != null)
      for (final scope in ServiceScope.inUnit(unit))
        for (final member in scope.members.whereType<MethodDeclaration>())
          if (member.name.lexeme == 'init' && member.parameters?.parameters.isEmpty == true && _isEmpty(member.body))
            member,
  ];

  static bool _isEmpty(FunctionBody body) => body is BlockFunctionBody && body.block.statements.isEmpty;
}

/// Reports the hooks that break [ServiceNoEmptyInit].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceNoEmptyInit rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    for (final init in ServiceNoEmptyInit.inUnit(node)) {
      final declaration = init.thisOrAncestorOfType<ClassDeclaration>();
      rule.reportAtToken(init.name, arguments: <Object>[declaration?.namePart.typeName.lexeme ?? 'the service']);
    }
  }
}
