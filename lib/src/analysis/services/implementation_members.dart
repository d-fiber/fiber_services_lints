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
import 'package:analyzer/dart/element/element.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_scope.dart';
import 'package:fiber_services_lints/src/analysis/services/stream_listen.dart';

/// What a member of an implementation is, in the order the class declares
/// them.
enum ImplementationPart {
  /// A field a constructor sets, with `this._x` or an initializer: a
  /// dependency of the service.
  dependency('a field its constructor sets'),

  /// A constructor.
  constructor('a constructor'),

  /// A field no constructor sets: initialized where it is declared, `late`
  /// or set later.
  field('a field its constructor does not set'),

  /// An override of a member of the contract, or of another supertype; of
  /// a service without a contract, a public member, which the app reads.
  contract('a member of the contract'),

  /// A member that overrides nothing, which `service_helpers_in_extension`
  /// moves to the extension of the service.
  helper('a helper'),

  /// An override of a hook of `ServiceImpl`, such as `init` or `dispose`.
  lifecycle("a hook of 'ServiceImpl'"),

  /// A field that keeps a `Timer`, `_expiryTimer`, below the hooks.
  timer('a timer'),

  /// A field that keeps a subscription to a stream, `_networkSub`, which
  /// comes last, below `dispose`.
  subscription('a subscription to a stream');

  /// How a diagnostic names the part.
  final String label;

  const ImplementationPart(this.label);
}

/// A member of an implementation written below one that comes after it,
/// with the first such member.
final class MisplacedMember {
  /// The member written too low.
  final ClassMember member;

  /// The first member above [member] that comes after it.
  final ClassMember above;

  /// What [member] is, as a diagnostic says it.
  final String label;

  /// The [member], of the [label], written below [above].
  const MisplacedMember({required this.member, required this.above, required this.label});
}

/// The members of the implementation of a service, in the order the class
/// declares them: the fields its constructor sets, its constructors, its
/// other fields, the members of its contract in the order of the contract,
/// then the hooks of `ServiceImpl`, `init` first and `dispose` last, its
/// timers, and its subscriptions to streams at the very bottom. Its helpers live in the
/// unnamed extension right below it.
///
/// ```dart
/// @Service()
/// final class TaskServiceImpl extends ServiceImpl implements TaskService {
///   final ClockService _clock; // ImplementationPart.dependency
///
///   TaskServiceImpl(this._clock); // ImplementationPart.constructor
///
///   late final ServicesTables _database; // ImplementationPart.field
///
///   @override
///   Observable<List<Task>> get tasks => ...; // ImplementationPart.contract
///
///   @override
///   Future<void> init() async { ... } // ImplementationPart.lifecycle
///
///   @override
///   Future<void> dispose() async { ... } // ImplementationPart.lifecycle
///
///   Timer? _reloadTimer; // ImplementationPart.timer
///
///   StreamSubscription<bool>? _networkSub; // ImplementationPart.subscription
/// }
///
/// extension on TaskServiceImpl {
///   void reload() { ... }
/// }
/// ```
final class ImplementationMembers {
  /// The hooks of `ServiceImpl` a service overrides, in the order the class
  /// declares them: `init` first, what the service reads in between, and
  /// `dispose` last.
  static const List<String> hooks = <String>['init', 'log', 'analytika', 'daemon', 'dispose'];

  /// The members of the class, in the order of the file.
  final List<ClassMember> members;

  /// The class.
  final ClassElement element;

  /// The name of the contract, or null when the service is read as itself.
  final String? contractName;

  /// The names of the members of the contract, in the order it declares
  /// them, or empty when it is declared in another file.
  final List<String> contractOrder;

  /// The names of the fields a constructor sets.
  final List<String> dependencies;

  const ImplementationMembers._({
    required this.members,
    required this.element,
    required this.contractName,
    required this.contractOrder,
    required this.dependencies,
  });

  /// The members of [service], declared in [unit], or null when its body
  /// has none.
  static ImplementationMembers? of({required ServiceDeclaration service, required CompilationUnit unit}) {
    final body = service.node.body;
    if (body is! BlockClassBody) return null;
    return ImplementationMembers._(
      members: body.members,
      element: service.element,
      contractName: service.contract?.name,
      contractOrder: _orderOf(contract: service.contract, unit: unit),
      dependencies: _dependenciesOf(body.members),
    );
  }

  /// What [member] is.
  ImplementationPart partOf(ClassMember member) {
    if (member is ConstructorDeclaration) return ImplementationPart.constructor;
    if (member is FieldDeclaration) {
      if (isSubscription(member)) return ImplementationPart.subscription;
      if (isTimer(member)) return ImplementationPart.timer;
      final isDependency =
          !member.isStatic && member.fields.variables.every((variable) => dependencies.contains(variable.name.lexeme));
      return isDependency ? ImplementationPart.dependency : ImplementationPart.field;
    }
    if (member is! MethodDeclaration) return ImplementationPart.helper;
    if (!isOverride(member)) {
      final isApi = contractName == null && !member.isStatic && !member.name.lexeme.startsWith('_');
      return isApi ? ImplementationPart.contract : ImplementationPart.helper;
    }
    final name = member.name.lexeme;
    return hooks.contains(name) && !contractOrder.contains(name)
        ? ImplementationPart.lifecycle
        : ImplementationPart.contract;
  }

  /// Whether [field] keeps a subscription to a stream, a
  /// `StreamSubscription` its constructor does not set.
  bool isSubscription(FieldDeclaration field) =>
      !field.isStatic &&
      field.fields.variables.every(
        (variable) =>
            !dependencies.contains(variable.name.lexeme) &&
            StreamListen.isSubscription(variable.declaredFragment?.element.type),
      );

  /// Whether [field] keeps a `Timer` of `dart:async` its constructor does
  /// not set.
  bool isTimer(FieldDeclaration field) =>
      !field.isStatic &&
      field.fields.variables.every(
        (variable) =>
            !dependencies.contains(variable.name.lexeme) &&
            ServiceScope.isDartType(variable.declaredFragment?.element.type, 'Timer'),
      );

  /// The methods, getters, setters and operators of the class that override
  /// nothing: the helpers, which belong in its extension.
  List<MethodDeclaration> get helpers => <MethodDeclaration>[
    for (final member in members)
      if (member is MethodDeclaration && partOf(member) == ImplementationPart.helper) member,
  ];

  /// The members written below one that comes after them, in the order of
  /// the class; the helpers are left out, since they leave the class, and
  /// so are the subscriptions, which `service_stream_subscription_field`
  /// keeps at the bottom.
  List<MisplacedMember> get misplaced {
    final misplaced = <MisplacedMember>[];
    final seen = <ClassMember>[];
    for (final member in members) {
      final part = partOf(member);
      if (part == ImplementationPart.helper || part == ImplementationPart.subscription) continue;
      final rank = rankOf(member);
      final above = seen.where((other) => rankOf(other) > rank).firstOrNull;
      if (above != null) {
        misplaced.add(
          MisplacedMember(
            member: member,
            above: above,
            label: _labelOf(member: member, above: above),
          ),
        );
      }
      seen.add(member);
    }
    return misplaced;
  }

  /// The rank of [member] in the order of the class: the lower comes first,
  /// and two members of the same rank keep the order they are written in.
  int rankOf(ClassMember member) {
    final part = partOf(member);
    final base = part.index * 10000;
    if (member is! MethodDeclaration) return base;
    final name = member.name.lexeme;
    return switch (part) {
      ImplementationPart.contract => base + (contractOrder.contains(name) ? contractOrder.indexOf(name) : 9999),
      ImplementationPart.lifecycle => base + hooks.indexOf(name),
      _ => base,
    };
  }

  /// Whether [method] overrides a member of the contract or of
  /// `ServiceImpl`: it is marked `@override`, or a supertype declares it.
  bool isOverride(MethodDeclaration method) {
    if (method.isStatic) return false;
    if (method.metadata.any((meta) => meta.name.name == 'override')) return true;
    final name = method.name.lexeme;
    return element.allSupertypes.any(
      (type) => type.getMethod(name) != null || type.getGetter(name) != null || type.getSetter(name) != null,
    );
  }

  /// The name of [member], where a diagnostic about it goes.
  static Token nameOf(ClassMember member) => switch (member) {
    FieldDeclaration(:final fields) => fields.variables.first.name,
    MethodDeclaration(:final name) => name,
    ConstructorDeclaration(:final name, :final typeName) => name ?? typeName?.token ?? member.beginToken,
    _ => member.beginToken,
  };

  String _labelOf({required ClassMember member, required ClassMember above}) {
    final part = partOf(member);
    if (part != partOf(above)) return part.label;
    final aboveName = nameOf(above).lexeme;
    return switch (part) {
      ImplementationPart.contract => "declared above '$aboveName' in '$contractName'",
      ImplementationPart.lifecycle => "a hook of 'ServiceImpl', which come in the order ${hooks.join(', ')}",
      _ => part.label,
    };
  }

  static List<String> _orderOf({required InterfaceElement? contract, required CompilationUnit unit}) {
    if (contract == null) return const <String>[];
    for (final declaration in unit.declarations) {
      final body = switch (declaration) {
        ClassDeclaration() when declaration.declaredFragment?.element == contract => declaration.body,
        MixinDeclaration() when declaration.declaredFragment?.element == contract => declaration.body,
        _ => null,
      };
      if (body is! BlockClassBody) continue;
      return <String>[
        for (final member in body.members)
          if (member is MethodDeclaration)
            member.name.lexeme
          else if (member is FieldDeclaration)
            for (final variable in member.fields.variables) variable.name.lexeme,
      ];
    }
    return const <String>[];
  }

  static List<String> _dependenciesOf(List<ClassMember> members) {
    final names = <String>[];
    for (final member in members) {
      if (member is! ConstructorDeclaration) continue;
      for (final parameter in member.parameters.parameters) {
        if (parameter is FieldFormalParameter) {
          names.add(parameter.name.lexeme);
        }
      }
      for (final initializer in member.initializers) {
        if (initializer is ConstructorFieldInitializer) {
          names.add(initializer.fieldName.name);
        }
      }
    }
    return names;
  }
}
