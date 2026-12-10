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
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';

/// The contract of a service declared in a file: the interface the app
/// reads, with the members it offers and the types they name.
///
/// ```dart
/// abstract interface class TaskService {
///   Observable<List<Task>> get tasks; // names Observable, List and Task
///
///   Future<void> toggle(TaskId id); // names Future, void and TaskId
/// }
/// ```
final class ContractDeclaration {
  /// The declaration of the contract.
  final ClassDeclaration node;

  /// The class of the contract.
  final InterfaceElement element;

  /// The services of the file read as this contract.
  final List<ServiceDeclaration> services;

  const ContractDeclaration._({required this.node, required this.element, required this.services});

  /// The contracts declared in [unit] that a service of [unit] is read as,
  /// in the order of the file.
  static List<ContractDeclaration> inUnit(CompilationUnit unit) {
    final services = ServiceDeclaration.inUnit(unit);
    return <ContractDeclaration>[
      for (final declaration in unit.declarations)
        if (declaration is ClassDeclaration) ?_of(declaration: declaration, services: services),
    ];
  }

  /// The name of the contract, where a diagnostic about it goes.
  Token get name => node.namePart.typeName;

  /// The members of the contract, in the order of the file.
  List<ClassMember> get members {
    final body = node.body;
    return body is BlockClassBody ? body.members : const <ClassMember>[];
  }

  /// The names [member] declares: one for a method, each variable of a
  /// field.
  static List<Token> namesOf(ClassMember member) => switch (member) {
    MethodDeclaration(:final name) => <Token>[name],
    FieldDeclaration(:final fields) => <Token>[for (final variable in fields.variables) variable.name],
    _ => const <Token>[],
  };

  /// Every type [member] names, in its return type, its parameters and its
  /// type, type arguments and function types included, in the order of the
  /// source.
  static List<NamedType> typesOf(ClassMember member) {
    final collector = _NamedTypes();
    switch (member) {
      case MethodDeclaration(:final returnType, :final parameters):
        returnType?.accept(collector);
        parameters?.accept(collector);
      case FieldDeclaration(:final fields):
        fields.type?.accept(collector);
      default:
        break;
    }
    return collector.types;
  }

  static ContractDeclaration? _of({required ClassDeclaration declaration, required List<ServiceDeclaration> services}) {
    final element = declaration.declaredFragment?.element;
    if (element == null) return null;
    final implementations = <ServiceDeclaration>[
      for (final service in services)
        if (service.contract == element) service,
    ];
    if (implementations.isEmpty) return null;
    return ContractDeclaration._(node: declaration, element: element, services: implementations);
  }
}

/// Collects the named types of a type annotation or a parameter list.
final class _NamedTypes extends RecursiveAstVisitor<void> {
  final List<NamedType> types = <NamedType>[];

  @override
  void visitNamedType(NamedType node) {
    types.add(node);
    super.visitNamedType(node);
  }
}
