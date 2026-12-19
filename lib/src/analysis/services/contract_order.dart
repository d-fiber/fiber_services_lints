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
import 'package:analyzer/dart/element/type.dart';
import 'package:fiber_services_lints/src/analysis/services/contract_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_types.dart';

/// What a member of a contract is, in the order the contract declares them.
enum ContractPart {
  /// A getter of an observable, which the app follows.
  observable('an observable'),

  /// Another getter.
  getter('a getter'),

  /// A method that returns a value.
  query('a method that returns a value'),

  /// A method, or a setter, that returns nothing, `void` or `Future<void>`:
  /// it changes something.
  command('a method that changes something');

  /// How a diagnostic names the part.
  final String label;

  const ContractPart(this.label);
}

/// A member of a contract written below one that comes after it, with the
/// first such member.
final class MisplacedContractMember {
  /// The member written too low.
  final ClassMember member;

  /// The first member above [member] that comes after it.
  final ClassMember above;

  /// What [member] is.
  final ContractPart part;

  /// The [member], a [part], written below [above].
  const MisplacedContractMember({required this.member, required this.above, required this.part});
}

/// The order of the members of a contract: its observables, its other
/// getters, its methods that return a value, then its methods that change
/// something, each group in the order it is written. The app reads what it
/// can follow first, and the implementation follows the same order.
///
/// ```dart
/// abstract interface class TaskService {
///   Observable<List<Task>> get tasks; // ContractPart.observable
///
///   int get limit; // ContractPart.getter
///
///   Task? find(TaskId id); // ContractPart.query
///
///   Future<void> remove(TaskId id); // ContractPart.command
/// }
/// ```
abstract final class ContractOrder {
  /// What [member] is.
  static ContractPart partOf(ClassMember member) {
    if (member is FieldDeclaration) {
      final type = member.fields.variables.first.declaredFragment?.element.type;
      return ServiceTypes.isObservable(type) ? ContractPart.observable : ContractPart.getter;
    }
    if (member is! MethodDeclaration) return ContractPart.command;
    final element = member.declaredFragment?.element;
    if (member.isGetter) {
      return ServiceTypes.isObservable(element?.returnType) ? ContractPart.observable : ContractPart.getter;
    }
    if (member.isSetter) return ContractPart.command;
    return _returnsNothing(element?.returnType) ? ContractPart.command : ContractPart.query;
  }

  /// The members of [contract] written below one that comes after them, in
  /// the order of the contract.
  static List<MisplacedContractMember> misplacedIn(ContractDeclaration contract) {
    final misplaced = <MisplacedContractMember>[];
    final seen = <ClassMember>[];
    for (final member in contract.members) {
      final part = partOf(member);
      final above = seen.where((other) => partOf(other).index > part.index).firstOrNull;
      if (above != null) misplaced.add(MisplacedContractMember(member: member, above: above, part: part));
      seen.add(member);
    }
    return misplaced;
  }

  /// The members of [contract] in their order, each group in the order it is
  /// written.
  static List<ClassMember> orderedOf(ContractDeclaration contract) {
    final written = contract.members;
    return List<ClassMember>.of(written)..sort((a, b) {
      final byPart = partOf(a).index.compareTo(partOf(b).index);
      return byPart != 0 ? byPart : written.indexOf(a).compareTo(written.indexOf(b));
    });
  }

  static bool _returnsNothing(DartType? type) {
    if (type == null || type is VoidType) return true;
    if (type is! InterfaceType) return false;
    final isFuture = type.isDartAsyncFuture || type.isDartAsyncFutureOr;
    return isFuture && type.typeArguments.length == 1 && type.typeArguments.first is VoidType;
  }
}
