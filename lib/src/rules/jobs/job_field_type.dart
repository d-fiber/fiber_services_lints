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
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';
import 'package:fiber_services_lints/src/analysis/services/job_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on a field of a job that the queue cannot keep: a job is saved
/// until it runs, maybe at the next launch, so each field is `final` and of
/// a type the build knows how to store.
///
/// A field is an `int`, `double`, `bool`, `String`, `DateTime`,
/// `Duration`, `Uint8List`, an enum, or an extension type over one of them,
/// nullable or not, or a type kept by a `@Convert` of fiber_database.
///
/// Bad:
///
/// ```dart
/// @Job('upload_photos')
/// final class UploadPhotos extends JobTask {
///   final List<String> paths;
///
///   const UploadPhotos(this.paths);
/// }
/// ```
///
/// Good:
///
/// ```dart
/// @Job('upload_photo')
/// final class UploadPhoto extends JobTask {
///   final String path;
///
///   const UploadPhoto(this.path);
/// }
/// ```
///
/// There is no quick fix: a list becomes one job per element, or a
/// `String` the task encodes, and only the developer knows which.
final class JobFieldType extends AnalysisRule {
  /// The diagnostic: `{0}` is the field, `{1}` what is wrong with it.
  static const LintCode code = LintCode(
    'job_field_type',
    "The field '{0}' {1}: the queue saves a job until it runs, from its final fields of the types it stores.",
    correctionMessage:
        'Make it final, of int, double, bool, String, DateTime, Duration, Uint8List, an enum or an extension type '
        "over one of them, nullable or not, or add '@Convert' with a ColumnConverter; keep a list or an object as a "
        'String you encode.',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The types of `dart:core` a job stores.
  static const List<String> coreTypes = <String>['int', 'double', 'bool', 'String', 'DateTime', 'Duration'];

  /// The rule, as the plugin registers it.
  JobFieldType()
    : super(name: 'job_field_type', description: 'Each field of a job is final and of a type the queue stores.');

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));

  /// Whether the queue stores a field of [type].
  static bool isStored(DartType type) {
    final element = type.element;
    if (element is ExtensionTypeElement) {
      final wrapped = element.representation.type;
      return element.representation.isPublic &&
          wrapped.nullabilitySuffix != NullabilitySuffix.question &&
          _isValue(wrapped);
    }
    return _isValue(type);
  }

  static bool _isValue(DartType type) {
    final element = type.element;
    if (element is EnumElement) return element.isPublic;
    if (element is! ClassElement) return false;
    final library = '${element.library.uri}';
    if (library == 'dart:core') return coreTypes.contains(element.name);
    return element.name == 'Uint8List' && library == 'dart:typed_data';
  }

  /// Whether [field] carries `@Convert` of fiber_database, whose converter
  /// stores it.
  static bool isConverted(FieldDeclaration field) => field.metadata.any((annotation) {
    final element = annotation.element;
    final type = element is ConstructorElement ? element.enclosingElement : element;
    return type?.name == 'Convert' && '${type?.library?.uri}'.startsWith('package:fiber_database/');
  });
}

/// Reports the fields that break [JobFieldType].
final class _Visitor extends SimpleAstVisitor<void> {
  final JobFieldType rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final job in JobDeclaration.inUnit(node)) {
      final body = job.node.body;
      if (body is! BlockClassBody) continue;
      for (final field in body.members.whereType<FieldDeclaration>()) {
        if (field.isStatic) continue;
        _check(field);
      }
    }
  }

  void _check(FieldDeclaration field) {
    final isFinal = field.fields.isFinal;
    final isConverted = JobFieldType.isConverted(field);
    for (final variable in field.fields.variables) {
      final type = variable.declaredFragment?.element.type;
      final isStored = isConverted || (type != null && JobFieldType.isStored(type));
      final fault = !isFinal
          ? 'is not final'
          : (isStored ? null : 'is of type ${type?.getDisplayString()}, which the queue cannot store');
      if (fault == null) continue;
      rule.reportAtToken(variable.name, arguments: <Object>[variable.name.lexeme, fault]);
    }
  }
}
