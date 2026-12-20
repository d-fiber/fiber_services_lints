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
import 'package:fiber_services_lints/src/analysis/services/override_work.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on work written directly in an override of a service: the
/// overrides only orchestrate, and each piece of work is a method of the
/// unnamed extension below the class, whose name says what it does.
///
/// Bad:
///
/// ```dart
/// @Service()
/// final class TaskServiceImpl extends ServiceImpl implements TaskService {
///   ...
///   @override
///   Future<void> init() async {
///     _database = await ServicesTables.open();
///     reload();
///     log.task.loaded(count: _tasks.value.length);
///   }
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
///   Future<void> init() async {
///     await openDatabase();
///     reload();
///     logLoaded();
///   }
/// }
///
/// extension on TaskServiceImpl {
///   Future<void> openDatabase() async => _database = await ServicesTables.open();
///
///   void reload() { ... }
///
///   void logLoaded() => log.task.loaded(count: _tasks.value.length);
/// }
/// ```
///
/// An override, `init` included, calls the members of the
/// extension, and uses its parameters, its local variables, `if`, `return`,
/// `throw` and literals. It reports a field of the class, `log`,
/// `analytika`, `daemon` and `events` included, a preference, a top-level variable or
/// function of the file, `.stream`, `.listen`, `.value =`, a static member
/// and a constructor. A constructor thrown as an `Error` or an `Exception`,
/// `throw TaskTitleEmptyError()`, a `const` constructor, an enum value and
/// a `static const` or a top-level `const` are written in place, as
/// literals are. A getter that only exposes a field,
/// `=> _tasks.observable()`, is not read.
///
/// A statement that is one call of a field, or of `log`, `analytika`,
/// `jobs`, `events` or `daemon`, reached through getters and given only
/// parameters, local variables, getters of them, literals or enum values,
/// such as `_drafts.removeAt(index);` or `log.draft.discarded(id: id);`, is
/// written in place: `service_helper_inline` asks for it, so this rule
/// never asks for the helper back. `log.task.loaded(count: _tasks.value.length)`
/// reads a field in its argument, so it stays in the extension.
///
/// One diagnostic is reported per statement, on the first work it holds.
/// The quick fix moves the statement into a new method of the extension,
/// named after what it does, `openDatabase`, `logLoaded`, `closeTasks`, or
/// `listenToNetwork` for a subscription, and calls it in its place.
final class ServiceOverridesCallExtension extends AnalysisRule {
  /// The diagnostic: `{0}` is the override, `{1}` what it uses, such as
  /// `the field '_database'`.
  static const LintCode code = LintCode(
    'service_overrides_call_extension',
    "'{0}' uses {1} itself: an override of a service only calls the methods of its extension.",
    correctionMessage:
        "Move this statement into a method of the extension, named after what it does, and call it from '{0}'.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServiceOverridesCallExtension()
    : super(
        name: 'service_overrides_call_extension',
        description: 'An override of a service only calls the methods of its extension.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the work that breaks [ServiceOverridesCallExtension].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceOverridesCallExtension rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final service in ServiceDeclaration.inUnit(node)) {
      for (final work in OverrideWork.firstOfEachStatement(OverrideWork.of(service: service, unit: node))) {
        rule.reportAtNode(work.node, arguments: <Object>[work.member.name.lexeme, work.label]);
      }
    }
  }
}
