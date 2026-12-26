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

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';

/// A job of a services package: a concrete class that extends `JobTask` of
/// fiber_services, which the queue runs once the builder registered it from
/// its `@Job` annotation.
///
/// ```dart
/// @Job(name: 'upload_photo')
/// final class UploadPhoto extends JobTask { ... }
/// ```
final class JobDeclaration {
  /// The class every job extends.
  static const String jobTask = 'JobTask';

  /// The annotation the builder registers a job from.
  static const String job = 'Job';

  /// The declaration of the job.
  final ClassDeclaration node;

  /// The class of the job.
  final ClassElement element;

  const JobDeclaration._({required this.node, required this.element});

  /// The jobs declared in [unit], in the order they are written.
  static List<JobDeclaration> inUnit(CompilationUnit unit) => <JobDeclaration>[
    for (final declaration in unit.declarations)
      if (declaration is ClassDeclaration) ?of(declaration),
  ];

  /// The job [node] declares, or null when it declares none: an abstract
  /// class is the base of jobs, not one.
  static JobDeclaration? of(ClassDeclaration node) {
    final element = node.declaredFragment?.element;
    if (element == null || element.isAbstract || !isJob(element)) return null;
    return JobDeclaration._(node: node, element: element);
  }

  /// Whether [element] extends `JobTask`.
  static bool isJob(InterfaceElement element) => element.allSupertypes.any((type) => _isJobTask(type.element));

  /// The name of the job class, where a diagnostic about it goes.
  String get name => node.namePart.typeName.lexeme;

  /// The `@Job` of the job, or null when it has none.
  Annotation? get annotation {
    for (final annotation in node.metadata) {
      final annotated = annotation.element;
      final type = annotated is ConstructorElement ? annotated.enclosingElement : annotated;
      if (type?.name == job && ServiceDeclaration.isFromFiberServices(type)) return annotation;
    }
    return null;
  }

  /// Whether the job is periodic: it overrides `every`, here or in a
  /// class it extends, so the queue adds it on its own and no service has
  /// to.
  bool get isPeriodic => isPeriodicElement(element);

  /// Whether the job class [element] overrides `JobTask.every`.
  static bool isPeriodicElement(InterfaceElement element) {
    final getter = element.lookUpGetter(name: 'every', library: element.library);
    final owner = getter?.enclosingElement;
    return owner is InterfaceElement && !_isJobTask(owner);
  }

  /// Whether the `@Job` of the job sets `isBackground: true`, so that its
  /// task runs in a worker isolate.
  bool get isBackground => isBackgroundElement(element);

  /// Whether the job class [element] is annotated `@Job(..., isBackground: true)`.
  static bool isBackgroundElement(ClassElement element) {
    for (final annotation in element.metadata.annotations) {
      final annotated = annotation.element;
      final type = annotated is ConstructorElement ? annotated.enclosingElement : annotated;
      if (type?.name != job || !ServiceDeclaration.isFromFiberServices(type)) continue;
      return annotation.computeConstantValue()?.getField('isBackground')?.toBoolValue() ?? false;
    }
    return false;
  }

  /// The getter [name] the job class declares itself, or null.
  MethodDeclaration? getterOf(String name) {
    final body = node.body;
    if (body is! BlockClassBody) return null;
    for (final member in body.members) {
      if (member is MethodDeclaration && member.isGetter && member.name.lexeme == name) return member;
    }
    return null;
  }

  /// The unnamed constructor the job class declares, or null.
  ConstructorDeclaration? get unnamedConstructor {
    final body = node.body;
    if (body is! BlockClassBody) return null;
    for (final member in body.members) {
      if (member is ConstructorDeclaration && member.name == null) return member;
    }
    return null;
  }

  /// The job class that holds [node], or null outside a job.
  static JobDeclaration? enclosing(AstNode node) {
    for (AstNode? parent = node; parent != null; parent = parent.parent) {
      if (parent is ClassDeclaration) return of(parent);
    }
    return null;
  }

  static bool _isJobTask(InterfaceElement element) =>
      element.name == jobTask && ServiceDeclaration.isFromFiberServices(element);
}
