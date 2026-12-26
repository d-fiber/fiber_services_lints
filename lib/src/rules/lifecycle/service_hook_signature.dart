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
import 'package:analyzer/error/error.dart';
import 'package:fiber_lint/rule_kit.dart';
import 'package:fiber_services_lints/src/analysis/hooks/hook_signature.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on an `initialize()` of a service written in another form than
/// the one its body asks for. `ServiceImpl` declares
/// `Future<void> initialize()`, and a service picks one of three forms, so
/// the signature tells what it waits for:
///
/// - `Future<void> initialize() async => listenToNetwork();` when nothing is
///   awaited;
/// - `Future<void> initialize() => loadVersion();` for one step that is;
/// - `Future<void> initialize() async { ... }` for several.
///
/// Bad:
///
/// ```dart
/// @override
/// FutureOr<void> initialize() => listenToNetwork();
///
/// @override
/// Future<void> initialize() async => await loadVersion();
///
/// @override
/// Future<void> initialize() async {
///   await loadVersion();
/// }
/// ```
///
/// Good:
///
/// ```dart
/// @override
/// Future<void> initialize() async => listenToNetwork();
///
/// @override
/// Future<void> initialize() => loadVersion();
/// ```
///
/// An `async` arrow whose expression is a `Future` drops `async`, so the
/// start waits for that `Future` itself. A block that awaits nothing is
/// `Future<void> initialize() async { ... }`, or `Future<void> initialize()`
/// without `async` when it returns a `Future`. The quick fix writes the
/// form, removing `async` and the `await` of a single step.
final class ServiceHookSignature extends CodeRule {
  /// The diagnostic: `{0}` is `initialize` as written, `{1}` the form it takes,
  /// `{2}` why.
  static const LintCode code = LintCode(
    'service_hook_signature',
    "'{0}' is written '{1}' when {2}.",
    correctionMessage:
        "Write 'Future<void> initialize() async => ...' when nothing is awaited, 'Future<void> initialize() => ...' for one step that is, "
        "and 'Future<void> initialize() async { ... }' for several.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServiceHookSignature()
    : super(
        code: code,
        description:
            "The 'initialize' of a service is 'Future<void> initialize() async => ...' when nothing is awaited, 'Future<void> initialize() => ...' "
            "for one step that is, and 'Future<void> initialize() async { ... }' for several.",
      );

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(rule: this, context: context));
}

/// Reports the hooks that break [ServiceHookSignature].
final class _Visitor extends RuleVisitor<ServiceHookSignature> {
  _Visitor({required super.rule, required super.context});

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final service in ServiceDeclaration.inUnit(node)) {
      final signature = HookSignature.of(service);
      if (signature == null || signature.isWritten) continue;
      rule.reportAtToken(
        signature.method.name,
        arguments: <Object>[signature.written, signature.expected, signature.reason],
      );
    }
  }
}
