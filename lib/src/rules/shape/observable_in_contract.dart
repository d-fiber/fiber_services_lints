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
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';
import 'package:fiber_services_lints/src/analysis/services/value_stream_pair.dart';

/// A warning on a contract that gives one state twice, as a value and as a
/// stream: an `Observable<T>` gives both, its `value` now and its `stream`
/// for each change, and they can never disagree.
///
/// Bad:
///
/// ```dart
/// abstract interface class ClockService {
///   bool get isInit;
///
///   Stream<bool> get isInitStream;
/// }
/// ```
///
/// Good:
///
/// ```dart
/// abstract interface class ClockService {
///   Observable<bool> get isInit;
/// }
/// ```
///
/// The stream is found by its name, `isInitStream`, `isInitChanges`,
/// `onIsInitChanged` or `watchIsInit()`, and its type, `Stream<T>` for a
/// value `T`. A stream alone, with no value next to it, is not reported.
/// The quick fix changes the contract only: the implementation then keeps
/// a private observable, such as an `ObservableBoolean`, and returns its
/// `toObservable()`.
final class ObservableInContract extends AnalysisRule {
  /// The diagnostic: `{0}` is the value, `{1}` the stream, `{2}` the type.
  static const LintCode code = LintCode(
    'observable_in_contract',
    "'{0}' and '{1}' give the same state as a value and as a stream: give one 'Observable<{2}> get {0}' instead.",
    correctionMessage:
        "Replace both by 'Observable<{2}> get {0};', then make the implementation keep a private observable and "
        "return its 'toObservable()', whose 'value' and 'stream' replace them.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ObservableInContract()
    : super(
        name: 'observable_in_contract',
        description: 'A contract gives a state as one Observable, not as a value and a stream.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the pairs that break [ObservableInContract].
final class _Visitor extends SimpleAstVisitor<void> {
  final ObservableInContract rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final pair in ValueStreamPair.inUnit(node)) {
      rule.reportAtToken(pair.stream.name, arguments: <Object>[pair.name, pair.stream.name.lexeme, pair.type]);
    }
  }
}
