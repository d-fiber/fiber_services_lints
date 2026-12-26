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
import 'package:analyzer/dart/element/type.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';

/// The code of a service: the members of its implementation and those of
/// the extensions on it declared in its file, which the rules on how a
/// service is written read alike.
///
/// ```dart
/// @Service()
/// final class TaskServiceImpl extends ServiceImpl implements TaskService {
///   ... // read
/// }
///
/// extension on TaskServiceImpl {
///   ... // read
/// }
/// ```
final class ServiceScope {
  /// The service.
  final ServiceDeclaration service;

  /// The members of the implementation, in the order of the file.
  final List<ClassMember> members;

  /// The members of the extensions on the service, in the order of the
  /// file.
  final List<ClassMember> extensionMembers;

  const ServiceScope._({required this.service, required this.members, required this.extensionMembers});

  /// The services of [unit] that extend `ServiceImpl`, with their code.
  static List<ServiceScope> inUnit(CompilationUnit unit) => <ServiceScope>[
    for (final service in ServiceDeclaration.inUnit(unit))
      if (service.isExtendingServiceImpl)
        ServiceScope._(
          service: service,
          members: switch (service.node.body) {
            BlockClassBody(:final members) => members,
            _ => const <ClassMember>[],
          },
          extensionMembers: <ClassMember>[
            for (final declaration in unit.declarations)
              if (declaration is ExtensionDeclaration &&
                  declaration.onClause?.extendedType.type?.element == service.element)
                if (declaration.body case final BlockClassBody body) ...body.members,
          ],
        ),
  ];

  /// The members of the implementation and of its extensions.
  List<ClassMember> get allMembers => <ClassMember>[...members, ...extensionMembers];

  /// The names the service declares: those of the members of the
  /// implementation, of its extensions and of its contract.
  Set<String> get memberNames => <String>{
    for (final member in allMembers) ...namesOf(member),
    if (service.contract case final InterfaceElement contract) ...<String>[
      for (final getter in contract.getters) ?getter.name,
      for (final method in contract.methods) ?method.name,
      for (final setter in contract.setters) ?setter.name,
    ],
  };

  /// Whether [member] overrides a member of a supertype, as an override of
  /// the contract or of a hook of `ServiceImpl`.
  static bool isOverride(ClassMember member) =>
      member is MethodDeclaration &&
      member.metadata.any((annotation) => annotation.name.name == 'override' && annotation.arguments == null);

  /// The names [member] declares.
  static List<String> namesOf(ClassMember member) => switch (member) {
    MethodDeclaration(:final name) => <String>[name.lexeme],
    FieldDeclaration(:final fields) => fields.variables.map((variable) => variable.name.lexeme).toList(),
    _ => const <String>[],
  };

  /// Whether [type] is, or extends, the class [name] of `dart:core` or
  /// `dart:async`.
  static bool isDartType({required DartType? type, required String name}) {
    if (type is! InterfaceType) return false;
    bool isNamed(InterfaceElement element) =>
        element.name == name && (element.library.isDartCore || element.library.isDartAsync);
    return isNamed(type.element) || type.allSupertypes.any((supertype) => isNamed(supertype.element));
  }
}
