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
import 'package:fiber_services_lints/src/analysis/services/contract_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/contract_order.dart';
import 'package:fiber_services_lints/src/analysis/services/implementation_members.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on a member of a contract written below one that comes after
/// it, in the order: the observables, the other getters, the methods that
/// return a value, then the methods that change something. Every contract
/// then reads the same way, what the app follows before what it asks, and
/// `service_impl_member_order` writes the implementation in that order too.
///
/// Bad:
///
/// ```dart
/// abstract interface class TaskService {
///   /// Adds a task.
///   Future<void> add(String title);
///
///   /// The tasks, oldest first.
///   Observable<List<Task>> get tasks;
/// }
/// ```
///
/// Good:
///
/// ```dart
/// abstract interface class TaskService {
///   /// The tasks, oldest first.
///   Observable<List<Task>> get tasks;
///
///   /// Adds a task.
///   Future<void> add(String title);
/// }
/// ```
///
/// A method changes something when it returns `void` or `Future<void>`; any
/// other method returns a value. Each group keeps the order it is written
/// in. The quick fix writes the members of the contract again in that
/// order, with their comments.
final class ContractMemberOrder extends AnalysisRule {
  /// The diagnostic: `{0}` is the member, `{1}` what it is, `{2}` the member it goes above.
  static const LintCode code = LintCode(
    'contract_member_order',
    "'{0}' is {1}, so it comes above '{2}'.",
    correctionMessage:
        'Order the contract: its observables, its other getters, its methods that return a value, then its methods '
        'that change something.',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ContractMemberOrder()
    : super(
        name: 'contract_member_order',
        description:
            'A contract declares its observables, its other getters, its methods that return a value, then its '
            'methods that change something.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the members that break [ContractMemberOrder].
final class _Visitor extends SimpleAstVisitor<void> {
  final ContractMemberOrder rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final contract in ContractDeclaration.inUnit(node)) {
      for (final misplaced in ContractOrder.misplacedIn(contract)) {
        final name = ImplementationMembers.nameOf(misplaced.member);
        final above = ImplementationMembers.nameOf(misplaced.above).lexeme;
        rule.reportAtToken(name, arguments: <Object>[name.lexeme, misplaced.part.label, above]);
      }
    }
  }
}
