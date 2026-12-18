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

/// A warning on a member of a service, or of its contract, with a name the
/// service cannot take: `create`, which the builder refuses, since it
/// creates a service with its constructor and never calls a `create()`, and
/// `override`, which hides the `@override` annotation in the class, so
/// every `@override` of the file stops compiling.
///
/// Bad:
///
/// ```dart
/// abstract interface class DraftService {
///   Future<Draft> create();
///
///   void override(Draft draft);
/// }
/// ```
///
/// Good:
///
/// ```dart
/// abstract interface class DraftService {
///   Future<Draft> start();
///
///   void force(Draft draft);
/// }
/// ```
///
/// The rule says it before `dart run fiber_services:build` refuses the
/// file. There is no quick fix: the new name is a choice.
final class ServiceReservedNames extends AnalysisRule {
  /// The names a service and its contract cannot take, with why.
  static const Map<String, String> reserved = <String, String>{
    'create': 'the builder creates a service with its constructor and refuses a create()',
    'override': "it hides the '@override' annotation in the class",
  };

  /// The diagnostic: `{0}` is the name, `{1}` the class, `{2}` why.
  static const LintCode code = LintCode(
    'service_reserved_names',
    "'{0}' of '{1}' is a name a service cannot take: {2}.",
    correctionMessage: "Give '{0}' another name, such as one that says what it does.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServiceReservedNames()
    : super(
        name: 'service_reserved_names',
        description: 'A service and its contract never name a member create or override.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the members that break [ServiceReservedNames].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceReservedNames rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    final services = ServiceDeclaration.inUnit(node);
    final contracts = <Object?>[for (final service in services) service.contract];
    for (final declaration in node.declarations) {
      if (declaration is! ClassDeclaration) continue;
      final element = declaration.declaredFragment?.element;
      final isService = services.any((service) => service.node == declaration);
      if (!isService && !contracts.contains(element)) continue;
      final body = declaration.body;
      if (body is! BlockClassBody) continue;
      for (final member in body.members) {
        if (member is! MethodDeclaration) continue;
        final why = ServiceReservedNames.reserved[member.name.lexeme];
        if (why == null) continue;
        rule.reportAtToken(
          member.name,
          arguments: <Object>[member.name.lexeme, declaration.namePart.typeName.lexeme, why],
        );
      }
    }
  }
}
