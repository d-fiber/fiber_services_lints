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
import 'package:fiber_services_lints/src/analysis/services/implementation_members.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on a method, getter, setter or operator of a service that
/// overrides nothing: the implementation only turns its contract into
/// `@override` members, and its helpers live in the unnamed extension right
/// below it, so the class reads as the contract it fulfills.
///
/// Bad:
///
/// ```dart
/// @Service()
/// final class TaskServiceImpl extends ServiceImpl implements TaskService {
///   ...
///   @override
///   Future<void> remove(TaskId id) async {
///     ...
///     _reload();
///   }
///
///   void _reload() { ... }
///
///   static Task _taskOf(TaskRow row) => Task(...);
/// }
/// ```
///
/// Good:
///
/// ```dart
/// @Service()
/// final class TaskServiceImpl extends ServiceImpl implements TaskService {
///   ...
///   @override
///   Future<void> remove(TaskId id) async {
///     ...
///     reload();
///   }
/// }
///
/// extension on TaskServiceImpl {
///   void reload() { ... }
///
///   Task taskOf(TaskRow row) => Task(...);
/// }
/// ```
///
/// An unnamed extension is seen only in its file, so its members need no
/// leading `_`, and it reads the private fields of the class. It has no
/// name to call a static member with, so a static helper becomes an
/// instance member. The quick fix moves the helper into the extension,
/// creating it below the class when there is none, drops the `_` of its
/// name when the file uses that name nowhere else, removes `static`, and
/// renames its uses in the file. It is not offered when the helper is used
/// where no instance is, such as in a static member or an initializer, or
/// when it reads a static member of the class without its class name.
final class ServiceHelpersInExtension extends AnalysisRule {
  /// The diagnostic: `{0}` is the helper, `{1}` the service.
  static const LintCode code = LintCode(
    'service_helpers_in_extension',
    "'{0}' overrides nothing: '{1}' only declares its fields, its constructors and the members of its contract.",
    correctionMessage: "Move '{0}' to the unnamed extension on '{1}', right below the class.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServiceHelpersInExtension()
    : super(
        name: 'service_helpers_in_extension',
        description: 'The helpers of a service live in the unnamed extension below it.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the helpers that break [ServiceHelpersInExtension].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceHelpersInExtension rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final service in ServiceDeclaration.inUnit(node)) {
      for (final helper
          in ImplementationMembers.of(service: service, unit: node)?.helpers ?? const <MethodDeclaration>[]) {
        rule.reportAtToken(helper.name, arguments: <Object>[helper.name.lexeme, service.name.lexeme]);
      }
    }
  }
}
