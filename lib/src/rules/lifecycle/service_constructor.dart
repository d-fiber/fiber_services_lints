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
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on a constructor of a service that receives no other service.
///
/// The builder creates each service with the services its constructor asks
/// for, and nothing else: a service that needs none has nothing to
/// receive, so it declares no constructor at all, and every service
/// without a dependency reads the same.
///
/// Bad:
///
/// ```dart
/// @Service()
/// final class ClockServiceImpl extends ServiceImpl implements ClockService {
///   ClockServiceImpl();
/// }
/// ```
///
/// Good:
///
/// ```dart
/// @Service()
/// final class ClockServiceImpl extends ServiceImpl implements ClockService {}
/// ```
///
/// The quick fix deletes the constructor, with its comment. A constructor
/// that does some work keeps it until the work moves into `init()`.
final class ServiceConstructor extends AnalysisRule {
  /// The diagnostic: `{0}` is the constructor.
  static const LintCode code = LintCode(
    'service_constructor',
    "'{0}' receives no service: a service without dependency declares no constructor.",
    correctionMessage: "Delete '{0}', and move any work it does into 'init()'.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServiceConstructor()
    : super(name: 'service_constructor', description: 'A service without dependency declares no constructor.');

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));

  /// Whether [constructor] does nothing but create the service: no
  /// initializer, and an empty body or none.
  static bool doesNothing(ConstructorDeclaration constructor) =>
      constructor.initializers.isEmpty &&
      constructor.redirectedConstructor == null &&
      constructor.factoryKeyword == null &&
      switch (constructor.body) {
        EmptyFunctionBody() => true,
        BlockFunctionBody(:final block) => block.statements.isEmpty,
        _ => false,
      };
}

/// Reports the constructors that break [ServiceConstructor].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceConstructor rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final service in ServiceDeclaration.inUnit(node)) {
      for (final member in service.node.body.members) {
        if (member is! ConstructorDeclaration || member.parameters.parameters.isNotEmpty) continue;
        final name = member.name;
        final written = '${service.name.lexeme}${name == null ? '' : '.${name.lexeme}'}()';
        rule.reportAtNode(member.typeName ?? member, arguments: <Object>[written]);
      }
    }
  }
}
