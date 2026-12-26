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

import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/error/error.dart';
import 'package:fiber_lint/rule_kit.dart';
import 'package:fiber_services_lints/src/analysis/events/event_declaration.dart';
import 'package:fiber_services_lints/src/analysis/hooks/hook_signature.dart';
import 'package:fiber_services_lints/src/analysis/jobs/job_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/contract_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_extension.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';
import 'package:fiber_services_lints/src/rules/lifecycle/initialize_functions.dart';

/// A warning on a service that only runs work once at start: its contract
/// has no member, and its implementation holds nothing and overrides only
/// `initialize()`.
///
/// Such a service gives the app nothing to read and keeps nothing while
/// the app runs: it is an `@Initialize()` function of `lib/init.dart`,
/// which `Services.initialize()` calls before it creates the services.
///
/// Bad:
///
/// ```dart
/// // lib/src/analytics/analytics_service.dart
/// abstract interface class AnalyticsService {}
///
/// @Service(isInternal: true)
/// final class AnalyticsServiceImpl extends ServiceImpl implements AnalyticsService {
///   @override
///   Future<void> initialize() => initializeAnalytika();
/// }
///
/// extension on AnalyticsServiceImpl {
///   Future<void> initializeAnalytika() => Analytika.initialize();
/// }
/// ```
///
/// Good:
///
/// ```dart
/// // lib/init.dart
/// @Initialize()
/// Future<void> initializeAnalytika() => Analytika.initialize();
/// ```
///
/// A service is left alone when its constructor receives another service,
/// when it declares a field, such as an observable, a timer or a
/// subscription, when it overrides another member than `initialize()`, when its
/// file declares a job or an event, or when its work reads what
/// `ServiceImpl` gives, such as `log`, `analytika`, `daemon` or `events`,
/// which an `@Initialize()` function does not have: a service that only
/// listens to an event keeps its `initialize()`. The functions of `lib/init.dart` run in the
/// order of the file, before every service, so the `order` of `@Service`
/// has nothing to carry over. There is no quick fix: the build writes the
/// service in `lib/gen/services.g.dart`, so the service file, the function
/// and the generated code change together, followed by a build.
final class ServiceInitializeOnly extends CodeRule {
  /// The diagnostic: `{0}` is the contract, `{1}` the service, `{2}` the
  /// function to write.
  static const LintCode code = LintCode(
    'service_initialize_only',
    "'{0}' has no member and '{1}' only runs 'initialize()': work done once at start is an '@Initialize()' function.",
    correctionMessage:
        "Write '@Initialize() {2}' in 'lib/${InitializeFunctions.file}' with the work of 'initialize()', remove '{0}', "
        "'{1}' and its extension, then run the build.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServiceInitializeOnly()
    : super(code: code, description: "A service that only runs work at start is an '@Initialize()' function.");

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(rule: this, context: context));

  /// The `initialize()` of [service] when it is all the service does, or null.
  static MethodDeclaration? initializeOnlyOf({required ServiceDeclaration service, required CompilationUnit unit}) {
    MethodDeclaration? initialize;
    for (final member in service.node.body.members) {
      switch (member) {
        case ConstructorDeclaration(:final parameters, :final initializers, :final body):
          final isBare = parameters.parameters.isEmpty && initializers.isEmpty && body is! BlockFunctionBody;
          if (!isBare) return null;
        case MethodDeclaration(:final name) when name.lexeme == 'initialize' && !member.isStatic:
          initialize = member;
        default:
          return null;
      }
    }
    if (initialize == null || (initialize.parameters?.parameters.isNotEmpty ?? true)) return null;
    final extension = ServiceExtension(service: service, unit: unit, content: '');
    final reads = _ServiceReads(service: service, extension: extension);
    initialize.body.accept(reads);
    for (final method in extension.methods) {
      method.accept(reads);
    }
    return reads.isFound ? null : initialize;
  }

  /// The signature of the `@Initialize()` function that replaces [initialize] of
  /// [contract]: the helper `initialize()` only calls, else `initialize` and the
  /// contract without `Service`, as `Future<void> initializeAnalytics()`.
  static String functionOf({required MethodDeclaration initialize, required String contract}) {
    final returned = HookSignature.formOf(initialize).isAwaitingNothing ? 'void' : 'Future<void>';
    final called = _calledHelperOf(initialize.body);
    final base = contract.replaceFirst(RegExp(r'Service$'), '');
    return '$returned ${called ?? 'initialize$base'}()';
  }

  static String? _calledHelperOf(FunctionBody body) {
    final expression = switch (body) {
      ExpressionFunctionBody(:final expression) => expression,
      BlockFunctionBody(:final block) when block.statements.length == 1 => switch (block.statements.single) {
        ExpressionStatement(:final expression) => expression,
        ReturnStatement(:final expression) => expression,
        _ => null,
      },
      _ => null,
    };
    final bare = expression is AwaitExpression ? expression.expression : expression;
    if (bare is! MethodInvocation || bare.target != null || bare.argumentList.arguments.isNotEmpty) return null;
    return bare.methodName.element?.enclosingElement is ExtensionElement ? bare.methodName.name : null;
  }
}

/// Finds what an `@Initialize()` function cannot do: read `this`, `super`
/// or a member of the service and its supertypes, such as `log`.
final class _ServiceReads extends RecursiveAstVisitor<void> {
  final ServiceDeclaration service;
  final ServiceExtension extension;
  bool isFound = false;

  _ServiceReads({required this.service, required this.extension});

  @override
  void visitThisExpression(ThisExpression node) => isFound = true;

  @override
  void visitSuperExpression(SuperExpression node) => isFound = true;

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    final element = node.element;
    final owner = element?.enclosingElement;
    if (owner is InterfaceElement && !_isStatic(element) && _isOfService(owner)) {
      isFound = true;
    }
  }

  bool _isOfService(InterfaceElement owner) =>
      owner == service.element || service.element.allSupertypes.any((type) => type.element == owner);

  static bool _isStatic(Element? element) => element is ExecutableElement && element.isStatic;
}

/// Reports the contracts that break [ServiceInitializeOnly].
final class _Visitor extends RuleVisitor<ServiceInitializeOnly> {
  _Visitor({required super.rule, required super.context});

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null ||
        JobDeclaration.inUnit(node).isNotEmpty ||
        EventDeclaration.inUnit(node).isNotEmpty) {
      return;
    }
    for (final contract in ContractDeclaration.inUnit(node)) {
      if (contract.members.isNotEmpty || contract.services.length != 1) continue;
      final service = contract.services.single;
      final initialize = ServiceInitializeOnly.initializeOnlyOf(service: service, unit: node);
      if (initialize == null) continue;
      rule.reportAtToken(
        contract.name,
        arguments: <Object>[
          contract.name.lexeme,
          service.name.lexeme,
          ServiceInitializeOnly.functionOf(initialize: initialize, contract: contract.name.lexeme),
        ],
      );
    }
  }
}
