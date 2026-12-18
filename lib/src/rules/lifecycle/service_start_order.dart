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
import 'package:analyzer/error/error.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on a dependency of a service created after it: the order of
/// `@Service(order: ...)` creates the smaller orders first, so a service
/// cannot need one of a larger order, and `dart run fiber_services:build`
/// refuses it. The rule says it before the build.
///
/// Bad:
///
/// ```dart
/// @Service(order: -1)
/// final class SessionServiceImpl extends ServiceImpl implements SessionService {
///   final ClockService _clock; // order 0, created after the session
///
///   SessionServiceImpl(this._clock);
/// }
/// ```
///
/// Good:
///
/// ```dart
/// @Service(order: -1)
/// final class ClockServiceImpl extends ServiceImpl implements ClockService { ... }
///
/// @Service(order: -1)
/// final class SessionServiceImpl extends ServiceImpl implements SessionService {
///   final ClockService _clock;
///
///   SessionServiceImpl(this._clock);
/// }
/// ```
///
/// A service without an order has the order `0`. A lazy service is not
/// created by `Services.initialize()`, so it is not checked, and what a
/// lazy dependency needs counts as needed by the service that reads it, as
/// the builder reads it. Only the services the analyzer finds in the
/// library of the contract are read. There is no quick fix: which order
/// changes is a choice.
final class ServiceStartOrder extends AnalysisRule {
  /// The diagnostic: `{0}` is the service, `{1}` its order, `{2}` the
  /// service it needs, `{3}` its order.
  static const LintCode code = LintCode(
    'service_start_order',
    "'{0}' (order {1}) needs '{2}' (order {3}), which is created after it: a service is created after what it "
        'needs, and the build refuses it.',
    correctionMessage: "Give '{2}' an order of {1} or less, or '{0}' one of {3} or more.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServiceStartOrder()
    : super(name: 'service_start_order', description: 'A service never needs a service created after it.');

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the dependencies that break [ServiceStartOrder].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceStartOrder rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final service in ServiceDeclaration.inUnit(node)) {
      final element = service.element;
      if (ServiceDeclaration.isLazy(element)) continue;
      final order = ServiceDeclaration.orderOf(element);
      final constructor = service.node.body is BlockClassBody
          ? (service.node.body as BlockClassBody).members
                .whereType<ConstructorDeclaration>()
                .where((member) => member.name == null && member.factoryKeyword == null)
                .firstOrNull
          : null;
      if (constructor == null) continue;
      for (final parameter in constructor.parameters.parameters) {
        final type = parameter.declaredFragment?.element.type.element;
        if (type is! InterfaceElement) continue;
        final seen = <ClassElement>{element};
        for (final needed in _createdFor(type: type, seen: seen)) {
          final neededOrder = ServiceDeclaration.orderOf(needed);
          if (neededOrder <= order) continue;
          rule.reportAtNode(parameter, arguments: <Object>[element.name ?? '', order, needed.name ?? '', neededOrder]);
          break;
        }
      }
    }
  }

  /// The services `Services.initialize()` creates for a dependency of
  /// [type]: its services, or what they need when they are lazy.
  static List<ClassElement> _createdFor({required InterfaceElement type, required Set<ClassElement> seen}) {
    final services = type is ClassElement && ServiceDeclaration.isServiceElement(type)
        ? <ClassElement>[type]
        : ServiceDeclaration.implementationsOf(type);
    return <ClassElement>[
      for (final service in services)
        if (seen.add(service))
          if (ServiceDeclaration.isLazy(service)) ..._neededBy(service: service, seen: seen) else service,
    ];
  }

  static List<ClassElement> _neededBy({required ClassElement service, required Set<ClassElement> seen}) {
    final constructor = service.unnamedConstructor;
    if (constructor == null) return const <ClassElement>[];
    return <ClassElement>[
      for (final parameter in constructor.formalParameters)
        if (parameter.type.element case final InterfaceElement type) ..._createdFor(type: type, seen: seen),
    ];
  }
}
