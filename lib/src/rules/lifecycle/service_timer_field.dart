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
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/error/error.dart';
import 'package:fiber_services_lints/src/analysis/services/implementation_members.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on a field of a service that keeps a `Timer` and is not
/// private, named `_<what>Timer`, nullable, neither `late` nor `final`.
///
/// A timer is started when the service needs it and set back to `null`
/// once cancelled, so its field is nullable and set more than once; its
/// name says it is a timer wherever it is read.
///
/// Bad:
///
/// ```dart
/// @Service()
/// final class SessionServiceImpl extends ServiceImpl implements SessionService {
///   late Timer _expiry;
///   ...
/// }
/// ```
///
/// Good:
///
/// ```dart
/// @Service()
/// final class SessionServiceImpl extends ServiceImpl implements SessionService {
///   ...
///   @override
///   void init() => scheduleExpiry();
///
///   Timer? _expiryTimer;
/// }
/// ```
///
/// The field comes at the bottom of the class, below the hooks and above
/// the subscriptions, as `service_impl_member_order` asks. The quick fix
/// renames the field and its uses, makes it nullable, and drops `late` and
/// `final`.
final class ServiceTimerField extends AnalysisRule {
  /// The shape of the name of a field that keeps a timer.
  static final RegExp namePattern = RegExp(r'^_[a-z][A-Za-z0-9]*Timer$');

  /// The diagnostic: `{0}` is what breaks the rule, such as
  /// `'_expiry' is late`.
  static const LintCode code = LintCode(
    'service_timer_field',
    "{0}: a service keeps a timer in a private, nullable field named '_<what>Timer'.",
    correctionMessage: "Declare it 'Timer? {1};'.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServiceTimerField()
    : super(name: 'service_timer_field', description: 'A service keeps a timer in a nullable _<what>Timer field.');

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));

  /// The name a timer field [name] of [service] takes: itself when it has
  /// the shape, else `_` and what it times, followed by `Timer`. A field
  /// that says nothing of what it times, `_timer`, takes the name of the
  /// service: `_syncTimer` in `SyncServiceImpl`.
  static String expectedNameOf({required String name, required String service}) {
    if (namePattern.hasMatch(name)) return name;
    var bare = name.replaceFirst(RegExp('^_+'), '').replaceFirst(RegExp(r'[Tt]imer$'), '');
    if (bare.isEmpty) bare = service.replaceFirst(RegExp(r'(Service)?(Impl)?$'), '');
    if (bare.isEmpty) bare = 'service';
    return '_${bare[0].toLowerCase()}${bare.substring(1)}Timer';
  }

  /// What [variable] of [field] breaks, empty when nothing.
  static List<String> problemsOf({
    required FieldDeclaration field,
    required VariableDeclaration variable,
    required String service,
  }) {
    final name = variable.name.lexeme;
    final type = variable.declaredFragment?.element.type;
    return <String>[
      if (!namePattern.hasMatch(name)) "'$name' is not named '${expectedNameOf(name: name, service: service)}'",
      if (type?.nullabilitySuffix != NullabilitySuffix.question) "'$name' is not nullable",
      if (field.fields.lateKeyword != null) "'$name' is late",
      if (field.fields.isFinal) "'$name' is final",
    ];
  }
}

/// Reports the fields that break [ServiceTimerField].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceTimerField rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final service in ServiceDeclaration.inUnit(node)) {
      final members = ImplementationMembers.of(service: service, unit: node);
      if (members == null) continue;
      for (final field in members.members.whereType<FieldDeclaration>()) {
        if (!members.isTimer(field)) continue;
        for (final variable in field.fields.variables) {
          final problems = ServiceTimerField.problemsOf(field: field, variable: variable, service: service.name.lexeme);
          if (problems.isEmpty) continue;
          rule.reportAtToken(
            variable.name,
            arguments: <Object>[
              problems.join(', '),
              ServiceTimerField.expectedNameOf(name: variable.name.lexeme, service: service.name.lexeme),
            ],
          );
        }
      }
    }
  }
}
