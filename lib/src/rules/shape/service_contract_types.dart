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
import 'package:fiber_services_lints/src/analysis/services/contract_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/event_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';
import 'package:fiber_services_lints/src/analysis/services/service_types.dart';

/// A warning on a contract that names a type the app should never hold: a
/// row of a table, a generated type, a class of preferences, an
/// implementation, a private type, an event, or a type of `lib/src/` that
/// is not a contract.
///
/// The contract is what the app reads. Each type it names becomes part of
/// what the app depends on, so a row of a table there ties every screen to
/// the columns of the database, and a class of preferences lets a screen
/// write them past the service.
///
/// Bad:
///
/// ```dart
/// abstract interface class TaskService {
///   List<TaskRow> get rows;
/// }
/// ```
///
/// Good:
///
/// ```dart
/// abstract interface class TaskService {
///   Observable<List<Task>> get tasks; // Task lives in lib/models/
/// }
/// ```
///
/// A contract names the types of Dart, the types of other packages, such
/// as `Observable` or `Money`, the other contracts of the package, and the
/// models of its `lib/models/`. Every type is checked, those in the type
/// arguments and the function types included.
final class ServiceContractTypes extends AnalysisRule {
  /// The diagnostic: `{0}` is the member, `{1}` the contract, `{2}` the type,
  /// `{3}` what the type is.
  static const LintCode code = LintCode(
    'service_contract_types',
    "'{0}' of '{1}' exposes '{2}', {3}: a contract exposes only the models of 'lib/models/', other contracts, "
        'and the types of Dart and of other packages.',
    correctionMessage:
        "Expose a model of 'lib/models/' instead, which the implementation makes from '{2}', and keep '{2}' inside "
        'the package.',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServiceContractTypes()
    : super(
        name: 'service_contract_types',
        description: 'A contract exposes only models, contracts, and the types of Dart and of other packages.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));

  /// What [element], named by a contract of [source], is when the contract
  /// may not expose it, or null when it may.
  static String? issueOf({required Element element, required ServiceSource source}) {
    if (element is TypeParameterElement) return null;
    final uri = element.library?.uri;
    if (uri == null || !uri.isScheme('package') || uri.pathSegments.first != source.uri.pathSegments.first) {
      return null;
    }
    if (ServiceTypes.isWritable(_typeOf(element))) return null;
    final name = element.name ?? '';
    if (name.startsWith('_')) return 'a private type';
    final segments = uri.pathSegments;
    final isGenerated = segments.last.endsWith('.g.dart') || (segments.length > 2 && segments[1] == 'gen');
    if (isGenerated) return 'a generated type';
    if (ServiceTypes.isTableRow(element)) return 'a row of a table';
    if (ServiceTypes.isPreferenceHolder(element)) return 'a class of preferences';
    if (element is ClassElement && ServiceDeclaration.isServiceElement(element)) return 'an implementation';
    if (EventDeclaration.isEventElement(element)) return 'an event, which the app neither sends nor listens to';
    final isInSrc = segments.length > 2 && segments[1] == 'src';
    if (isInSrc && !(element is InterfaceElement && ServiceDeclaration.isContract(element))) {
      return "a type of 'lib/src/' that is not a contract";
    }
    return null;
  }

  static DartType? _typeOf(Element element) => element is InterfaceElement ? element.thisType : null;
}

/// Reports the types that break [ServiceContractTypes].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceContractTypes rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    final source = ServiceSource.of(node);
    if (source == null) return;
    for (final contract in ContractDeclaration.inUnit(node)) {
      for (final member in contract.members) {
        final names = ContractDeclaration.namesOf(member);
        if (names.isEmpty) continue;
        for (final type in ContractDeclaration.typesOf(member)) {
          final element = type.element;
          if (element == null) continue;
          final issue = ServiceContractTypes.issueOf(element: element, source: source);
          if (issue == null) continue;
          rule.reportAtToken(
            type.name,
            arguments: <Object>[names.first.lexeme, contract.name.lexeme, type.name.lexeme, issue],
          );
        }
      }
    }
  }
}
