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
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/error/error.dart';
import 'package:fiber_services_lints/src/analysis/services/job_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on a parameter added to a job since its part was built, that
/// the jobs already saved on a device do not have: without a default value
/// or `null`, such a job cannot be read back after the update.
///
/// The rule compares the constructor with the code the build wrote under
/// `lib/gen/jobs/`: a parameter that this code does not read yet is new.
/// It only reports a new parameter that is required, not nullable and
/// without a default value. A new job, or one whose part is not written
/// yet, is left alone: no device holds it.
///
/// Bad, `retries` added to a job already shipped:
///
/// ```dart
/// const UploadPhoto(this.path, {required this.retries});
/// ```
///
/// Good:
///
/// ```dart
/// const UploadPhoto(this.path, {this.retries = 3});
/// ```
///
/// There is no quick fix: only the developer knows the value an old job
/// should take.
final class JobParamNeedsDefault extends AnalysisRule {
  /// The diagnostic: `{0}` is the parameter, `{1}` the job.
  static const LintCode code = LintCode(
    'job_param_needs_default',
    "'{0}' is new to '{1}', whose jobs already saved on a device do not have it, so they could not be read back.",
    correctionMessage: "Give '{0}' a default value, or make it nullable.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  JobParamNeedsDefault()
    : super(
        name: 'job_param_needs_default',
        description: 'A parameter added to a job has a default value or is nullable.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));

  /// The source of the function the part of [unit] reads the job
  /// [className] back with, or null when the part does not read it yet.
  static String? decoderOf({required CompilationUnit unit, required String className}) {
    final library = unit.declaredFragment?.element;
    if (library == null) return null;
    for (final fragment in library.fragments) {
      final path = fragment.source.uri.path;
      if (!path.contains('/gen/jobs/')) continue;
      final text = fragment.source.contents.data;
      final start = text.indexOf('_\$decode$className(');
      if (start < 0) continue;
      final end = text.indexOf(');\n', start);
      return text.substring(start, end < 0 ? text.length : end);
    }
    return null;
  }
}

/// Reports the parameters that break [JobParamNeedsDefault].
final class _Visitor extends SimpleAstVisitor<void> {
  final JobParamNeedsDefault rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final job in JobDeclaration.inUnit(node)) {
      final constructor = job.unnamedConstructor;
      if (constructor == null) continue;
      final decoder = JobParamNeedsDefault.decoderOf(unit: node, className: job.name);
      if (decoder == null) continue;
      for (final parameter in constructor.parameters.parameters) {
        final element = parameter.declaredFragment?.element;
        final name = element?.name;
        if (element == null || name == null || decoder.contains("'$name'")) continue;
        final isTolerant = element.hasDefaultValue || element.type.nullabilitySuffix == NullabilitySuffix.question;
        if (isTolerant) continue;
        final token = parameter.name;
        if (token == null) continue;
        rule.reportAtToken(token, arguments: <Object>[name, job.name]);
      }
    }
  }
}
