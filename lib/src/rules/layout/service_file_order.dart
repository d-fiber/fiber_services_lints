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
import 'package:fiber_services_lints/src/analysis/layout/service_file_layout.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on a declaration of a file of services written below one that
/// comes after it: the file reads from the top, its constants, the log
/// messages it writes, the analytics events it sends, the jobs it queues, the events it sends, the
/// contract the rest of the app sees, then how the contract is done.
///
/// Bad:
///
/// ```dart
/// abstract interface class SyncService { ... }
///
/// @Job('upload_tasks')
/// final class UploadTasks extends JobTask { ... }
///
/// @Event('tasks_synced')
/// final class TasksSynced { ... }
///
/// @Log(tag: 'sync')
/// abstract final class SyncLogs { ... }
///
/// const Duration _timeout = Duration(seconds: 10);
/// ```
///
/// Good:
///
/// ```dart
/// const Duration _timeout = Duration(seconds: 10);
///
/// @Log(tag: 'sync')
/// abstract final class SyncLogs { ... }
///
/// @Analytics(tag: 'sync')
/// abstract final class SyncAnalytics { ... }
///
/// @Job('upload_tasks')
/// final class UploadTasks extends JobTask { ... }
///
/// @Event('tasks_synced')
/// final class TasksSynced { ... }
///
/// abstract interface class SyncService { ... }
///
/// @Service()
/// final class SyncServiceImpl extends ServiceImpl implements SyncService { ... }
/// ```
///
/// The implementation follows its contract directly, with nothing in
/// between, and its unnamed extension comes after it, at the bottom of the
/// file; `contract_without_extension` reports an extension on the contract.
/// Several jobs, or several events, keep the order they were written in. A constant is a
/// top-level `const` or `final` variable; a
/// `static const` of the implementation stays in it. The other
/// declarations, such as an enum the logs use, may sit anywhere but
/// between the contract and its implementation. The quick fix moves the
/// declaration, with its comments and annotations, above the first one that
/// comes after it, so the constants, the jobs and the events keep the order
/// they were written in.
final class ServiceFileOrder extends AnalysisRule {
  /// The diagnostic: `{0}` is the declaration, `{1}` what it is, `{2}` the
  /// declaration above it, `{3}` what that one is.
  static const LintCode code = LintCode(
    'service_file_order',
    "'{0}' is {1}, so it comes before '{2}', {3}.",
    correctionMessage:
        "Move '{0}' above '{2}': a service file declares its constants, its log messages, its analytics events, its jobs, its "
        'events, its contract, its implementation right below it, then the extension of the implementation.',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServiceFileOrder()
    : super(
        name: 'service_file_order',
        description:
            'A service file declares its constants, its log messages, its analytics events, its jobs, its events, its '
            'contract, its implementation right below it, then the extension of the implementation.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the declarations that break [ServiceFileOrder].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceFileOrder rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final misplaced in ServiceFileLayout.misplacedIn(node)) {
      final contract = misplaced.contract;
      rule.reportAtToken(
        misplaced.name,
        arguments: <Object>[
          ServiceFileLayout.labelOf(misplaced.declaration),
          contract == null ? misplaced.part.label : "the implementation of '$contract', which follows it directly",
          ServiceFileLayout.labelOf(misplaced.above),
          misplaced.abovePart.label,
        ],
      );
    }
  }
}
