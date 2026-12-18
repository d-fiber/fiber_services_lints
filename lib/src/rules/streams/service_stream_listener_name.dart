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
import 'package:fiber_services_lints/src/analysis/services/service_listen.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';
import 'package:fiber_services_lints/src/analysis/services/stream_listen.dart';

/// A warning on a method of the extension of a service that subscribes to a
/// stream without saying so: it is named `listenTo` and what the stream
/// gives, so the overrides that call it read as what the service follows.
///
/// Bad:
///
/// ```dart
/// extension on SyncServiceImpl {
///   void followNetwork() => _networkSub = daemon.network.stream.listen(syncWhenOnline);
/// }
/// ```
///
/// Good:
///
/// ```dart
/// extension on SyncServiceImpl {
///   void listenToNetwork() => _networkSub = daemon.network.stream.listen(syncWhenOnline);
/// }
/// ```
///
/// The name comes from the stream: `daemon.network.stream` gives
/// `listenToNetwork`, `_user.stream` gives `listenToUser`. A subscription
/// written in the handler of another one belongs to the method of the
/// first. The quick fix renames the method and its calls in the file, with
/// a number after the name when it is taken.
final class ServiceStreamListenerName extends AnalysisRule {
  /// The diagnostic: `{0}` is the method, `{1}` the name it takes.
  static const LintCode code = LintCode(
    'service_stream_listener_name',
    "'{0}' subscribes to a stream: a method of a service that subscribes is named 'listenTo' and what the stream gives.",
    correctionMessage: "Rename '{0}' to '{1}'.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServiceStreamListenerName()
    : super(
        name: 'service_stream_listener_name',
        description: 'A method of a service that subscribes to a stream is named listenTo and what it gives.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the methods that break [ServiceStreamListenerName].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceStreamListenerName rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final service in ServiceDeclaration.inUnit(node)) {
      final first = ServiceListen.firstByExtensionMethod(service: service, unit: node);
      for (final MapEntry(key: method, value: listen) in first.entries) {
        final name = method.name.lexeme;
        if (StreamListen.isListenerName(name)) continue;
        rule.reportAtToken(method.name, arguments: <Object>[name, StreamListen.nameOf(listen.node)]);
      }
    }
  }
}
