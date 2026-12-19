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

/// A warning on a member of a service written out of the order of an
/// implementation: the fields its constructor sets, its constructors, its
/// other fields, the members of its contract in the order the contract
/// declares them, the hooks of `ServiceImpl`, `init` first, the timers,
/// then the fields that keep a subscription to a stream. What the
/// service needs reads first, next to the constructor that receives it,
/// the members read as the contract does, how the service starts,
/// and the subscriptions it holds while it runs close the class.
///
/// Bad:
///
/// ```dart
/// abstract interface class TaskService {
///   Observable<List<Task>> get tasks;
///
///   Future<void> remove(TaskId id);
/// }
///
/// @Service()
/// final class TaskServiceImpl extends ServiceImpl implements TaskService {
///   late final ServicesTables _database;
///
///   TaskServiceImpl(this._clock);
///
///   final ClockService _clock;
///
///   @override
///   Future<void> init() async { ... }
///
///   @override
///   Future<void> remove(TaskId id) async { ... }
///
///   @override
///   Observable<List<Task>> get tasks => ...;
/// }
/// ```
///
/// Good:
///
/// ```dart
/// @Service()
/// final class TaskServiceImpl extends ServiceImpl implements TaskService {
///   final ClockService _clock;
///
///   TaskServiceImpl(this._clock);
///
///   late final ServicesTables _database;
///
///   @override
///   Observable<List<Task>> get tasks => ...;
///
///   @override
///   Future<void> remove(TaskId id) async { ... }
///
///   @override
///   Future<void> init() async { ... }
/// }
/// ```
///
/// The hooks of `ServiceImpl` come in the order `init`, `log`,
/// `analytika`, `daemon`. A member written below one that comes
/// after it is reported, with the first such member. The order of the
/// contract is read when the contract is declared in the same file; an
/// override of another supertype, such as `toString`, comes after the
/// members of the contract. The helpers are left to
/// `service_helpers_in_extension`, and the place of the subscriptions to
/// `service_stream_subscription_field`. The quick fix writes the members of the
/// class again in that order, each group keeping the order it was written
/// in. `fields_first` of fiber_lint leaves the services to this
/// rule.
final class ServiceImplMemberOrder extends AnalysisRule {
  /// The diagnostic: `{0}` is the member, `{1}` what it is, `{2}` the member it goes above.
  static const LintCode code = LintCode(
    'service_impl_member_order',
    "'{0}' is {1}, so it comes above '{2}'.",
    correctionMessage:
        'Order the class: the fields its constructor sets, its constructors, its other fields, the members of its '
        "contract in the order of the contract, 'init' and the other hooks, its timers, then its subscriptions to streams.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServiceImplMemberOrder()
    : super(
        name: 'service_impl_member_order',
        description:
            'A service declares the fields its constructor sets, its constructors, its other fields, the members of '
            "its contract in their order, 'init' and the other hooks, its timers, then its subscriptions.",
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the members that break [ServiceImplMemberOrder].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceImplMemberOrder rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final service in ServiceDeclaration.inUnit(node)) {
      final members = ImplementationMembers.of(service: service, unit: node);
      if (members == null) continue;
      for (final misplaced in members.misplaced) {
        final name = ImplementationMembers.nameOf(misplaced.member);
        final above = ImplementationMembers.nameOf(misplaced.above).lexeme;
        rule.reportAtToken(name, arguments: <Object>[name.lexeme, misplaced.label, above]);
      }
    }
  }
}
