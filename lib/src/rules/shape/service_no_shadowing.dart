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
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';
import 'package:fiber_services_lints/src/analysis/services/override_work.dart';
import 'package:fiber_services_lints/src/analysis/services/service_scope.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';
import 'package:fiber_services_lints/src/analysis/services/stream_listen.dart';

/// A warning on a local variable or a parameter of a service named as a
/// member of the service, of its implementation, its extensions or its
/// contract, or as one of the tools `ServiceImpl` gives it, such as `log`
/// or `events`: inside, the name reads the local rather than the member, which
/// a reader, and a later change, easily mix up.
///
/// Bad:
///
/// ```dart
/// // the contract has `Observable<Duration> get remaining;`
/// void tick() {
///   final remaining = _remaining.value - CountdownServiceImpl.tick;
///   if (remaining > Duration.zero) _remaining.value = remaining;
/// }
/// ```
///
/// Good:
///
/// ```dart
/// void tick() {
///   final nextRemaining = _remaining.value - CountdownServiceImpl.tick;
///   if (nextRemaining > Duration.zero) _remaining.value = nextRemaining;
/// }
/// ```
///
/// The parameters of an override keep the names of the contract, and the
/// parameter of a setter of the extension, `setVolume(double volume)`, is
/// named after what it sets: both are left alone, as are the parameters
/// of a constructor.
final class ServiceNoShadowing extends AnalysisRule {
  /// The diagnostic: `{0}` is the name, `{1}` what it is, `{2}` the service.
  static const LintCode code = LintCode(
    'service_no_shadowing',
    "The {1} '{0}' has the name of a member of '{2}': inside, '{0}' reads the {1}, not the member.",
    correctionMessage: "Name it after what it holds here, such as 'next{3}' or 'new{3}'.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServiceNoShadowing()
    : super(name: 'service_no_shadowing', description: 'A local of a service does not take the name of a member.');

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the names that break [ServiceNoShadowing].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceNoShadowing rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final scope in ServiceScope.inUnit(node)) {
      final names = <String>{...scope.memberNames, ...OverrideWork.tools};
      final locals = _Locals();
      for (final member in scope.allMembers) {
        if (member is! MethodDeclaration) continue;
        member.body.accept(locals);
        if (ServiceScope.isOverride(member)) continue;
        for (final parameter in member.parameters?.parameters ?? const <FormalParameter>[]) {
          final name = parameter.name;
          if (name == null || _isSetterParameter(method: member.name.lexeme, parameter: name.lexeme)) continue;
          locals.found.add(_Local(name: name, what: 'parameter'));
        }
      }
      for (final local in locals.found) {
        final name = local.name.lexeme;
        if (!names.contains(name)) continue;
        rule.reportAtToken(
          local.name,
          arguments: <Object>[name, local.what, scope.service.name.lexeme, StreamListen.capitalized(name)],
        );
      }
    }
  }

  /// Whether [parameter] is the one of a setter named after it, as
  /// `setVolume(double volume)`.
  static bool _isSetterParameter({required String method, required String parameter}) =>
      method == 'set${StreamListen.capitalized(parameter)}';
}

/// A name declared inside a member.
final class _Local {
  final Token name;
  final String what;

  const _Local({required this.name, required this.what});
}

/// Collects the local variables, the loop variables and the parameters of
/// the functions written inside a body.
final class _Locals extends RecursiveAstVisitor<void> {
  final List<_Local> found = <_Local>[];

  @override
  void visitVariableDeclaration(VariableDeclaration node) {
    found.add(_Local(name: node.name, what: 'local'));
    super.visitVariableDeclaration(node);
  }

  @override
  void visitDeclaredIdentifier(DeclaredIdentifier node) {
    found.add(_Local(name: node.name, what: 'local'));
    super.visitDeclaredIdentifier(node);
  }

  @override
  void visitRegularFormalParameter(RegularFormalParameter node) {
    if (node.name case final Token name) found.add(_Local(name: name, what: 'parameter'));
    super.visitRegularFormalParameter(node);
  }
}
