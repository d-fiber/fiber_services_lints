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
import 'package:fiber_services_lints/src/analysis/services/event_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/package_barrel.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';
import 'package:fiber_services_lints/src/analysis/services/service_types.dart';

/// What an export of the library of the package does wrong, and what it
/// exports instead.
final class BarrelExportIssue {
  /// The export.
  final ExportDirective directive;

  /// What it exports that the app should not read.
  final String reason;

  /// What to do instead.
  final String advice;

  /// The contracts the export shows instead, or null when the fix cannot
  /// write it: an empty list removes the export.
  final List<String>? contracts;

  /// The [directive] that exports [reason], fixed by [advice], with the
  /// [contracts] it shows.
  const BarrelExportIssue({required this.directive, required this.reason, required this.advice, this.contracts});
}

/// A warning on an export of the library of a services package that gives
/// the app more than the contracts it reads and their models.
///
/// The library, `lib/services.dart` for the package `services`, is all the
/// app sees of the services. An implementation, a row of a table or a
/// class of preferences exported there lets a screen go past the contract.
///
/// Bad:
///
/// ```dart
/// export 'package:services/src/tasks/task_service.dart';
/// export 'package:services/models/tasks/task_row.dart';
/// ```
///
/// Good:
///
/// ```dart
/// export 'package:services/src/tasks/task_service.dart' show TaskService;
/// export 'package:services/models/tasks/task.dart';
/// ```
///
/// A file of a service is exported with `show` and the contracts of its
/// services that are not `internal`, or the service itself when it has no
/// contract, since the app then reads it as itself; the file of an internal
/// service is not exported, nor its events, which the services alone send and
/// listen to. The models of `lib/models/` are exported, except the rows of
/// the tables and the preferences, and of `lib/gen/` only `services.g.dart`,
/// which declares `Services`. The exports of other packages are left alone.
final class BarrelExportsContracts extends AnalysisRule {
  /// The diagnostic: `{0}` is the URI, `{1}` what it exports wrongly, `{2}`
  /// what to do instead.
  static const LintCode code = LintCode(
    'barrel_exports_contracts',
    "'{0}' exports {1}: the library of the package exports the contracts the app reads and the models they name.",
    correctionMessage: '{2}',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The generated file the library exports, which declares `Services`.
  static const String services = 'services.g.dart';

  /// The rule, as the plugin registers it.
  BarrelExportsContracts()
    : super(
        name: 'barrel_exports_contracts',
        description: 'The library of a services package exports the public contracts and the models, nothing else.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));

  /// The exports of [unit], the library of its package, that give the app
  /// more than it reads.
  static List<BarrelExportIssue> inUnit(CompilationUnit unit) {
    final source = ServiceSource.of(unit);
    if (source == null || !PackageBarrel.isBarrel(source.uri)) return const <BarrelExportIssue>[];
    return <BarrelExportIssue>[
      for (final directive in unit.directives)
        if (directive is ExportDirective) ?_issueOf(directive: directive, source: source),
    ];
  }

  static BarrelExportIssue? _issueOf({required ExportDirective directive, required ServiceSource source}) {
    final library = directive.libraryExport?.exportedLibrary;
    final uri = library?.uri;
    if (library == null || uri == null || !uri.isScheme('package')) return null;
    final segments = uri.pathSegments;
    if (segments.first != source.uri.pathSegments.first || segments.length < 3) return null;
    return switch (segments[1]) {
      'src' => _sourceIssueOf(directive: directive, library: library),
      'gen' when segments.last != services => BarrelExportIssue(
        directive: directive,
        reason: 'generated code',
        advice: "Remove the export: of 'lib/gen/', the app reads only 'services.g.dart'.",
        contracts: const <String>[],
      ),
      'models' => _modelIssueOf(directive: directive, library: library),
      _ => null,
    };
  }

  static BarrelExportIssue? _sourceIssueOf({required ExportDirective directive, required LibraryElement library}) {
    final services = library.classes.where(ServiceDeclaration.isServiceElement).toList();
    if (services.isEmpty) {
      return BarrelExportIssue(
        directive: directive,
        reason: "a file of 'lib/src/' that declares no service",
        advice: "Remove the export, and move what the app reads to 'lib/models/'.",
        contracts: const <String>[],
      );
    }
    final contracts = <String>[
      for (final service in services)
        if (!ServiceDeclaration.isInternal(service)) ?(ServiceDeclaration.contractOf(service)?.name ?? service.name),
    ];
    if (contracts.isEmpty) {
      return BarrelExportIssue(
        directive: directive,
        reason: 'an internal service',
        advice: 'Remove the export: an internal service is given to the other services only, never to the app.',
        contracts: const <String>[],
      );
    }
    final shown = PackageBarrel.namesOf<ShowCombinator>(directive);
    final events = <String>[
      for (final element in library.classes)
        if (EventDeclaration.isEventElement(element) && (shown?.contains(element.name) ?? false)) ?element.name,
    ];
    if (events.isNotEmpty) {
      return BarrelExportIssue(
        directive: directive,
        reason: <String>[for (final event in events) "the event '$event'"].join(', '),
        advice:
            "Write 'show ${contracts.join(', ')}': the app neither sends nor listens to the events of the services.",
        contracts: contracts,
      );
    }
    if (shown != null && shown.isNotEmpty && shown.every(contracts.contains)) return null;
    return BarrelExportIssue(
      directive: directive,
      reason: 'more than the contract of its service',
      advice: "Write 'show ${contracts.join(', ')}'.",
      contracts: contracts,
    );
  }

  static BarrelExportIssue? _modelIssueOf({required ExportDirective directive, required LibraryElement library}) {
    final shown = PackageBarrel.namesOf<ShowCombinator>(directive);
    final hidden = PackageBarrel.namesOf<HideCombinator>(directive) ?? const <String>[];
    final wrong = <String>[
      for (final element in <Element>[...library.classes, ...library.topLevelVariables])
        if (_isExported(element: element, shown: shown, hidden: hidden)) ?_wrongModelOf(element),
    ];
    if (wrong.isEmpty) return null;
    return BarrelExportIssue(
      directive: directive,
      reason: wrong.join(', '),
      advice:
          'Remove the export or hide them: the app reads the models the contracts name, never the tables nor '
          'the preferences.',
    );
  }

  static bool _isExported({required Element element, required List<String>? shown, required List<String> hidden}) {
    final name = element.name;
    return name != null && !name.startsWith('_') && (shown?.contains(name) ?? true) && !hidden.contains(name);
  }

  static String? _wrongModelOf(Element element) {
    if (ServiceTypes.isTableRow(element)) return "'${element.name}', a row of a table";
    if (ServiceTypes.isPreferenceHolder(element)) return "'${element.name}', a class of preferences";
    if (element is TopLevelVariableElement && ServiceTypes.isPreference(element.type)) {
      return "'${element.name}', a preference";
    }
    return null;
  }
}

/// Reports the exports that break [BarrelExportsContracts].
final class _Visitor extends SimpleAstVisitor<void> {
  final BarrelExportsContracts rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    for (final issue in BarrelExportsContracts.inUnit(node)) {
      rule.reportAtNode(
        issue.directive.uri,
        arguments: <Object>[issue.directive.uri.stringValue ?? '', issue.reason, issue.advice],
      );
    }
  }
}
