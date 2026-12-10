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
import 'package:fiber_services_lints/src/analysis/services/owned_resource.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on a field of an implementation that holds something to
/// release, an observable, a database, a stream controller or
/// subscription, a timer, and that its `dispose()` never releases: the
/// services are disposed when the app or a test stops them, and what stays
/// open keeps listeners, files and timers alive after them.
///
/// Bad:
///
/// ```dart
/// @Service()
/// final class SyncServiceImpl extends ServiceImpl implements SyncService {
///   final ObservableBoolean _isSyncing = ObservableBoolean();
/// }
/// ```
///
/// Good:
///
/// ```dart
/// @Service()
/// final class SyncServiceImpl extends ServiceImpl implements SyncService {
///   final ObservableBoolean _isSyncing = ObservableBoolean();
///
///   @override
///   Future<void> dispose() async {
///     await _isSyncing.close();
///   }
/// }
/// ```
///
/// Something to release is a value whose type has a `close()`, `cancel()`
/// or `dispose()` method that takes no argument. A field its constructor
/// sets is a dependency, which its own service releases, and is not
/// reported. The release may sit in a helper of the extension that
/// `dispose()` calls.
final class ServiceClosesResources extends AnalysisRule {
  /// The diagnostic: `{0}` is the field, `{1}` its type, `{2}` the service,
  /// `{3}` the method that releases it.
  static const LintCode code = LintCode(
    'service_closes_resources',
    "'{0}' holds a '{1}' that '{2}' never releases: a service calls '{0}.{3}()' in its 'dispose()'.",
    correctionMessage: "Call '{0}.{3}()' in 'dispose()', so the resource is released with the service.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServiceClosesResources()
    : super(
        name: 'service_closes_resources',
        description: 'A service releases in its dispose() what it opens and keeps in a field.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the fields that break [ServiceClosesResources].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceClosesResources rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final service in ServiceDeclaration.inUnit(node)) {
      for (final resource in OwnedResource.unreleasedOf(service: service, unit: node)) {
        rule.reportAtToken(
          resource.variable.name,
          arguments: <Object>[resource.name, resource.type, service.name.lexeme, resource.release],
        );
      }
    }
  }
}
