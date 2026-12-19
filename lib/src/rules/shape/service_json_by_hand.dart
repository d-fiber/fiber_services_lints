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
import 'package:fiber_services_lints/src/analysis/services/json_by_hand.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on a function of a service file that converts a model to JSON,
/// or back, by hand. The model carries its JSON: annotated with `@Json()`
/// of fiber_json, it gets `fromJson` and `toJson` from the build, which a
/// `PreferenceObject` of the model, a request or a job reads with no codec
/// to pass.
///
/// Bad:
///
/// ```dart
/// final PreferenceObject<Cost> _budget = PreferenceObject(key: 'budget', defaultValue: Cost.zero);
///
/// const String _minorUnitsKey = 'minor_units';
///
/// Object? _costToJson(Cost cost) => <String, Object>{_minorUnitsKey: cost.minorUnits};
///
/// Cost _costFromJson(Object json) {
///   if (json is! Map<String, Object?>) throw const FormatException('A budget is a JSON object.');
///   return Cost(minorUnits: json[_minorUnitsKey]! as int);
/// }
/// ```
///
/// Good, in `lib/models/tasks/cost.dart`:
///
/// ```dart
/// @Json()
/// final class Cost {
///   final int minorUnits;
///
///   const Cost({required this.minorUnits});
///
///   factory Cost.fromJson(Object? json) => _$CostFromJson(json);
///
///   Map<String, Object?> toJson() => _$CostToJson(this);
/// }
/// ```
///
/// A function writes a model as JSON when it takes one model of the package
/// and returns a map or a list it builds; it reads a model from JSON when it
/// takes an `Object?` or a `Map` and returns a model, reading the keys of a
/// map or testing the value against `Map`. A call to `Cost.fromJson(json)`
/// or `cost.toJson()`, such as to read the body of a response, is left
/// alone. The private constants of the keys that only these functions read
/// are named in the message, since they go with them. There is no quick
/// fix: the names of the keys the build writes may differ from those
/// already stored, which a model keeps with `@JsonName`.
final class ServiceJsonByHand extends AnalysisRule {
  /// The diagnostic: `{0}` is the function, `{1}` what it does, `{2}` the
  /// model, `{3}` the keys that go with it.
  static const LintCode code = LintCode(
    'service_json_by_hand',
    "'{0}' {1} by hand{3}: the model carries its JSON, '@Json() final class {2}' with "
        "'factory {2}.fromJson(Object? json)' and 'Map<String, Object?> toJson()'.",
    correctionMessage:
        'Annotate the model with @Json() in lib/models/, run the build, then remove the function and read '
        'fromJson and toJson of the model.',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServiceJsonByHand()
    : super(
        name: 'service_json_by_hand',
        description:
            'A service file never converts a model to JSON or back by hand: the model carries its JSON with '
            '@Json().',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the conversions that break [ServiceJsonByHand].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceJsonByHand rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    final source = ServiceSource.of(node);
    if (source == null || !source.isInSrc) return;
    for (final conversion in JsonByHand.inUnit(unit: node, source: source)) {
      final name = switch (conversion.node) {
        FunctionDeclaration(:final name) => name,
        MethodDeclaration(:final name) => name,
        _ => null,
      };
      if (name == null) continue;
      final keys = conversion.keys;
      rule.reportAtToken(
        name,
        arguments: <Object>[
          conversion.name,
          conversion.isWriting ? "writes a '${conversion.model}' as JSON" : "reads a '${conversion.model}' from JSON",
          conversion.model,
          keys.isEmpty ? '' : ", with ${keys.map((key) => "'$key'").join(', ')}",
        ],
      );
    }
  }
}
