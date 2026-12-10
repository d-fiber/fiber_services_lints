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
import 'package:fiber_services_lints/src/analysis/services/contract_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';
import 'package:fiber_services_lints/src/analysis/services/service_types.dart';

/// A warning on a contract that exposes an observable the app could
/// change: a `MutableObservable`, such as an `ObservableBoolean` or an
/// `ObservableObject<T>`, or a preference, such as a `PreferenceBoolean`.
///
/// The state of a service changes through its contract, where the service
/// checks, logs and keeps it. An observable the app can `set` skips all
/// of that, so the contract exposes an `Observable<T>`, which can only be
/// read.
///
/// Bad:
///
/// ```dart
/// abstract interface class SyncService {
///   ObservableBoolean get isSyncing;
/// }
/// ```
///
/// Good:
///
/// ```dart
/// abstract interface class SyncService {
///   Observable<bool> get isSyncing;
/// }
/// ```
///
/// The quick fix changes the type in the contract; the implementation then
/// returns the `toObservable()` of its observable or of its preference.
final class ReadOnlyObservableInContract extends AnalysisRule {
  /// The diagnostic: `{0}` is the member, `{1}` the contract, `{2}` the
  /// type, `{3}` the type of its values.
  static const LintCode code = LintCode(
    'read_only_observable_in_contract',
    "'{0}' of '{1}' exposes '{2}', which the app could change: a contract exposes 'Observable<{3}>', which can "
        'only be read.',
    correctionMessage:
        "Declare it 'Observable<{3}>', and make the implementation return the 'toObservable()' of its observable or "
        'of its preference.',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ReadOnlyObservableInContract()
    : super(
        name: 'read_only_observable_in_contract',
        description: 'A contract exposes an Observable, never an observable or a preference that can be changed.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));

  /// The writable types named by the contracts of [unit], with the type of
  /// their values, in the order of the file.
  static List<WritableType> inUnit(CompilationUnit unit) {
    if (ServiceSource.of(unit) == null) return const <WritableType>[];
    final found = <WritableType>[];
    for (final contract in ContractDeclaration.inUnit(unit)) {
      for (final member in contract.members) {
        final names = ContractDeclaration.namesOf(member);
        if (names.isEmpty) continue;
        for (final type in ContractDeclaration.typesOf(member)) {
          final dartType = type.type;
          final value = dartType == null ? null : ServiceTypes.valueOf(dartType);
          if (value == null || !ServiceTypes.isWritable(dartType)) continue;
          found.add(WritableType(node: type, member: names.first.lexeme, contract: contract.name.lexeme, value: value));
        }
      }
    }
    return found;
  }
}

/// A type of a contract that can be changed, and the `Observable<T>` that
/// replaces it.
final class WritableType {
  /// The type, as written in the contract.
  final NamedType node;

  /// The name of the member that names it.
  final String member;

  /// The name of the contract.
  final String contract;

  /// The type of its values, such as `bool`.
  final String value;

  /// The [node] of [member] in [contract], whose values are [value]s.
  const WritableType({required this.node, required this.member, required this.contract, required this.value});
}

/// Reports the types that break [ReadOnlyObservableInContract].
final class _Visitor extends SimpleAstVisitor<void> {
  final ReadOnlyObservableInContract rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    for (final found in ReadOnlyObservableInContract.inUnit(node)) {
      rule.reportAtNode(
        found.node,
        arguments: <Object>[found.member, found.contract, found.node.toSource(), found.value],
      );
    }
  }
}
