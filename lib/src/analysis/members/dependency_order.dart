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
import 'package:fiber_services_lints/src/analysis/members/implementation_members.dart';
import 'package:fiber_services_lints/src/analysis/members/implementation_part.dart';

/// A dependency of a service, a field or a parameter of its constructor,
/// written below one whose type comes after its own.
final class MisplacedDependency {
  /// The name of the dependency written too low, where a diagnostic goes.
  final Token name;

  /// The type of that dependency, such as `ClockService`.
  final String type;

  /// The name of the first dependency above it whose type comes after.
  final String above;

  /// The type of [above].
  final String aboveType;

  /// The dependency [name] of [type], written below [above] of [aboveType].
  const MisplacedDependency({required this.name, required this.type, required this.above, required this.aboveType});
}

/// One dependency of a service, as a field or a parameter of its
/// constructor: the node, its name and its type.
final class Dependency {
  /// The field declaration or the parameter.
  final AstNode node;

  /// The name of the field.
  final Token name;

  /// The type of the field, as written, such as `ClockService`.
  final String type;

  const Dependency._({required this.node, required this.name, required this.type});
}

/// The order of the dependencies of a service: the fields its constructor
/// sets, and the parameters that set them, sorted by the name of their
/// type, so two services that need the same services list them alike.
///
/// ```dart
/// @Service()
/// final class SyncServiceImpl extends ServiceImpl implements SyncService {
///   final ClockService _clock;
///
///   final TaskService _task;
///
///   SyncServiceImpl({required this._clock, required this._task});
/// }
/// ```
abstract final class DependencyOrder {
  /// The fields of [members] that keep a dependency, in the order of the
  /// class: one variable each.
  static List<Dependency> fieldsOf(ImplementationMembers members) => <Dependency>[
    for (final member in members.members)
      if (member is FieldDeclaration &&
          member.fields.variables.length == 1 &&
          members.partOf(member) == ImplementationPart.dependency)
        Dependency._(
          node: member,
          name: member.fields.variables.first.name,
          type: member.fields.variables.first.declaredFragment?.element.type.getDisplayString() ?? '',
        ),
  ];

  /// The groups of parameters of the constructors of [members] that set a
  /// dependency, `this._x`: the positional ones and the named ones of each
  /// constructor, in the order they are written.
  static List<List<Dependency>> parametersOf(ImplementationMembers members) {
    final groups = <List<Dependency>>[];
    for (final member in members.members) {
      if (member is! ConstructorDeclaration) continue;
      final positional = <Dependency>[];
      final named = <Dependency>[];
      for (final parameter in member.parameters.parameters) {
        if (parameter is! FieldFormalParameter) continue;
        final dependency = Dependency._(
          node: parameter,
          name: parameter.name,
          type: parameter.declaredFragment?.element.type.getDisplayString() ?? '',
        );
        (parameter.isNamed ? named : positional).add(dependency);
      }
      groups
        ..add(positional)
        ..add(named);
    }
    return <List<Dependency>>[
      for (final group in groups)
        if (group.length > 1) group,
    ];
  }

  /// The dependencies of [members], fields and parameters, written below
  /// one whose type comes after their own.
  static List<MisplacedDependency> misplacedIn(ImplementationMembers members) => <MisplacedDependency>[
    for (final group in <List<Dependency>>[fieldsOf(members), ...parametersOf(members)]) ..._misplacedIn(group),
  ];

  /// [dependencies] sorted by their type, two of the same type keeping the
  /// order they are written in.
  static List<Dependency> sorted(List<Dependency> dependencies) => List<Dependency>.of(dependencies)
    ..sort((a, b) {
      final byType = a.type.compareTo(b.type);
      return byType != 0 ? byType : dependencies.indexOf(a).compareTo(dependencies.indexOf(b));
    });

  static List<MisplacedDependency> _misplacedIn(List<Dependency> dependencies) {
    final misplaced = <MisplacedDependency>[];
    final seen = <Dependency>[];
    for (final dependency in dependencies) {
      final above = seen.where((other) => other.type.compareTo(dependency.type) > 0).firstOrNull;
      if (above != null) {
        misplaced.add(
          MisplacedDependency(
            name: dependency.name,
            type: dependency.type,
            above: above.name.lexeme,
            aboveType: above.type,
          ),
        );
      }
      seen.add(dependency);
    }
    return misplaced;
  }
}
