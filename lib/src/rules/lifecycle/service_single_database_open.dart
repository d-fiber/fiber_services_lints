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
import 'package:analyzer/file_system/file_system.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on a service that opens the database of the package, with
/// `ServicesTables.open()`, when another file of the package opens it too:
/// each open makes its own connection to the same file, whose writes and
/// streams the other one does not see, and both write at once.
///
/// Bad:
///
/// ```dart
/// // lib/src/tasks/task_service.dart
/// Future<void> openDatabase() async => _database = await ServicesTables.open();
///
/// // lib/src/drafts/draft_service.dart
/// Future<void> openDatabase() async => _database = await ServicesTables.open();
/// ```
///
/// Good:
///
/// ```dart
/// // lib/src/tasks/task_service.dart
/// Future<void> openDatabase() async => _database = await ServicesTables.open();
///
/// // lib/src/drafts/draft_service.dart
/// final TaskService _tasks; // reads and writes the drafts through the service that owns the tables
/// ```
///
/// The other files of `lib/` are read as text, the generated ones left out,
/// so an open written in another file is seen once that file is saved.
final class ServiceSingleDatabaseOpen extends AnalysisRule {
  /// The diagnostic: `{0}` is the other files that open the database.
  static const LintCode code = LintCode(
    'service_single_database_open',
    'The database is opened here and in {0}: each open is its own connection to the same file, whose writes and '
        'streams the other does not see.',
    correctionMessage:
        'Open it in one service that owns the tables, and read them through its contract everywhere else.',
    severity: DiagnosticSeverity.WARNING,
  );

  /// `ServicesTables.open(`, as text.
  static final RegExp _open = RegExp(r'\bServicesTables\s*\.\s*open\s*\(');

  /// The rule, as the plugin registers it.
  ServiceSingleDatabaseOpen()
    : super(name: 'service_single_database_open', description: 'One service of the package opens its database.');

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(rule: this, context: context));

  /// The paths, relative to `lib/`, of the hand-written files of the
  /// package of [file] other than [file] that open the database.
  static List<String> otherOpensOf(File file) {
    var folder = file.parent;
    while (!folder.getFile('pubspec.yaml').exists) {
      final parent = folder.parent;
      if (parent.path == folder.path) return const <String>[];
      folder = parent;
    }
    final lib = folder.getFolder('lib');
    final found = <String>[];
    void read(Folder current) {
      for (final child in current.getChildren()) {
        if (child is Folder) {
          read(child);
        } else if (child is File &&
            child.path != file.path &&
            child.path.endsWith('.dart') &&
            !child.path.endsWith('.g.dart') &&
            _open.hasMatch(child.readAsStringSync())) {
          found.add(child.path.substring(lib.path.length + 1).replaceAll(r'\', '/'));
        }
      }
    }

    if (lib.exists) read(lib);
    return found..sort();
  }
}

/// Reports the opens that break [ServiceSingleDatabaseOpen].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceSingleDatabaseOpen rule;
  final RuleContext context;

  _Visitor({required this.rule, required this.context});

  @override
  void visitCompilationUnit(CompilationUnit node) {
    final file = context.currentUnit?.file;
    if (ServiceSource.of(node) == null || file == null) return;
    final opens = _Opens();
    node.accept(opens);
    if (opens.calls.isEmpty) return;
    final others = ServiceSingleDatabaseOpen.otherOpensOf(file);
    if (others.isEmpty) return;
    for (final call in opens.calls) {
      rule.reportAtNode(call, arguments: <Object>[others.map((other) => "'lib/$other'").join(', ')]);
    }
  }
}

/// Collects the calls of `ServicesTables.open()`.
final class _Opens extends RecursiveAstVisitor<void> {
  final List<MethodInvocation> calls = <MethodInvocation>[];

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final target = node.target;
    if (node.methodName.name == 'open' && target is SimpleIdentifier && target.name == 'ServicesTables') {
      calls.add(node);
    }
    super.visitMethodInvocation(node);
  }
}
