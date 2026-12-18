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
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';
import 'package:fiber_services_lints/src/analysis/services/implementation_members.dart';
import 'package:fiber_services_lints/src/analysis/services/owned_resource.dart';
import 'package:fiber_services_lints/src/analysis/services/service_scope.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';
import 'package:fiber_services_lints/src/analysis/services/service_types.dart';

/// A warning on a field of a service that keeps state outside an
/// observable: a field that is not `final`, or a `final` `List`, `Set` or
/// `Map` changed in place. Nothing can follow it: a contract that gives it
/// later gives a value a screen reads once, and a test cannot wait for it
/// to change.
///
/// Bad:
///
/// ```dart
/// @Service()
/// final class PollServiceImpl extends ServiceImpl implements PollService {
///   DateTime? _fetchedAt;
///   final Set<PollId> _votedPollIds = <PollId>{};
/// }
///
/// extension on PollServiceImpl {
///   void markVoted(PollId pollId) => _votedPollIds.add(pollId);
/// }
/// ```
///
/// Good:
///
/// ```dart
/// @Service()
/// final class PollServiceImpl extends ServiceImpl implements PollService {
///   final ObservableObjectOrNull<DateTime> _fetchedAt = ObservableObjectOrNull<DateTime>();
///   final ObservableSet<PollId> _votedPollIds = ObservableSet<PollId>();
/// }
/// ```
///
/// A field set by the constructor, a subscription, a `Timer` and anything
/// with a `close()`, `cancel()` or `dispose()`, such as a connection, are
/// left alone, as are the observables and the preferences. A collection
/// changes in place with `add`, `remove`, `clear`, `[]=` and the like, in
/// the implementation or in its extensions.
final class ServiceMutableStateObservable extends AnalysisRule {
  /// The diagnostic: `{0}` is the field, `{1}` the service, `{2}` how it
  /// changes, `{3}` the observable that keeps it.
  static const LintCode code = LintCode(
    'service_mutable_state_observable',
    "'{0}' of '{1}' {2}, outside an observable: nothing reading it can learn it changed.",
    correctionMessage: "Keep it in a private '{3}', and change its value.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The methods that change a `List`, a `Set` or a `Map` in place.
  static const Set<String> inPlace = <String>{
    'add',
    'addAll',
    'addEntries',
    'clear',
    'fillRange',
    'insert',
    'insertAll',
    'putIfAbsent',
    'remove',
    'removeAt',
    'removeLast',
    'removeRange',
    'removeWhere',
    'replaceRange',
    'retainWhere',
    'setAll',
    'setRange',
    'shuffle',
    'sort',
    'update',
    'updateAll',
  };

  /// The rule, as the plugin registers it.
  ServiceMutableStateObservable()
    : super(
        name: 'service_mutable_state_observable',
        description: 'A service keeps the state it changes in observables.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the fields that break [ServiceMutableStateObservable].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceMutableStateObservable rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final scope in ServiceScope.inUnit(node)) {
      final members = ImplementationMembers.of(service: scope.service, unit: node);
      if (members == null) continue;
      final changes = _InPlaceChanges();
      for (final member in scope.allMembers) {
        member.accept(changes);
      }
      for (final member in scope.members) {
        if (member is! FieldDeclaration || member.isStatic || member.fields.isConst) continue;
        for (final variable in member.fields.variables) {
          final name = variable.name.lexeme;
          final element = variable.declaredFragment?.element;
          final type = element?.type;
          if (type == null || members.dependencies.contains(name) || _isAllowed(type)) continue;
          final String how;
          if (!member.fields.isFinal) {
            how = 'is a field set again';
          } else if (changes.byField[element] case final String method) {
            how = "is changed in place with '$method'";
          } else {
            continue;
          }
          rule.reportAtToken(
            variable.name,
            arguments: <Object>[name, scope.service.name.lexeme, how, ServiceTypes.observableFor(type)],
          );
        }
      }
    }
  }

  static bool _isAllowed(DartType type) =>
      type is DynamicType ||
      type is InvalidType ||
      ServiceTypes.isObservable(type) ||
      ServiceTypes.isPreference(type) ||
      ServiceScope.isDartType(type, 'StreamSubscription') ||
      ServiceScope.isDartType(type, 'Timer') ||
      OwnedResource.isResource(type);
}

/// Finds the fields changed in place, with the first method that changes
/// each.
final class _InPlaceChanges extends RecursiveAstVisitor<void> {
  final Map<Element, String> byField = <Element, String>{};

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (ServiceMutableStateObservable.inPlace.contains(node.methodName.name)) {
      _record(target: node.realTarget, change: node.methodName.name);
    }
    super.visitMethodInvocation(node);
  }

  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    final target = node.leftHandSide;
    if (target is IndexExpression) _record(target: target.realTarget, change: '[]=');
    super.visitAssignmentExpression(node);
  }

  void _record({required Expression? target, required String change}) {
    final element = switch (target) {
      SimpleIdentifier(:final element) => element,
      PropertyAccess(target: ThisExpression(), :final propertyName) => propertyName.element,
      _ => null,
    };
    final field = element is PropertyAccessorElement ? element.variable : element;
    if (field is FieldElement && !field.isStatic && _isCollection(field.type)) byField.putIfAbsent(field, () => change);
  }

  static bool _isCollection(DartType type) =>
      ServiceScope.isDartType(type, 'List') ||
      ServiceScope.isDartType(type, 'Set') ||
      ServiceScope.isDartType(type, 'Map');
}
