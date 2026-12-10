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
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';

/// A member of a contract that gives a state as a value, and the member
/// next to it that gives the same state as a stream: what one
/// `Observable<T>` gives at once, with `value` and `stream`.
///
/// The stream is found by its name: `isSyncingStream`, `isSyncingChanges`,
/// `onIsSyncingChanged` or `watchIsSyncing()`, of type `Stream<T>` where
/// the value is a `T`.
///
/// ```dart
/// abstract interface class SyncService {
///   bool get isSyncing; // value
///   Stream<bool> get isSyncingStream; // stream
/// }
/// ```
final class ValueStreamPair {
  /// The getter that gives the value.
  final MethodDeclaration value;

  /// The getter or method that gives the stream.
  final MethodDeclaration stream;

  /// The type of the value, as written, such as `bool`.
  final String type;

  const ValueStreamPair._({required this.value, required this.stream, required this.type});

  /// The pairs of the contracts declared in [unit], each contract of a
  /// service of [unit], in the order of the file.
  static List<ValueStreamPair> inUnit(CompilationUnit unit) {
    final contracts = <Object>[for (final service in ServiceDeclaration.inUnit(unit)) ?service.contract];
    final pairs = <ValueStreamPair>[];
    for (final declaration in unit.declarations) {
      final body = declaration is ClassDeclaration ? declaration.body : null;
      if (body is! BlockClassBody || !contracts.contains(declaration.declaredFragment?.element)) continue;
      final members = <MethodDeclaration>[
        for (final member in body.members)
          if (member is MethodDeclaration) member,
      ];
      for (final value in members) {
        final pair = _pairOf(value: value, members: members);
        if (pair != null) {
          pairs.add(pair);
        }
      }
    }
    return pairs;
  }

  /// The name of the value, which the observable takes, such as `isSyncing`.
  String get name => value.name.lexeme;

  static ValueStreamPair? _pairOf({required MethodDeclaration value, required List<MethodDeclaration> members}) {
    final type = value.returnType;
    if (!value.isGetter || type == null || _streamArgumentOf(type) != null) return null;
    final name = value.name.lexeme;
    final capitalized = name.isEmpty ? name : '${name[0].toUpperCase()}${name.substring(1)}';
    final getters = <String>['${name}Stream', '${name}Changes', 'on${capitalized}Changed'];
    for (final member in members) {
      final memberName = member.name.lexeme;
      final isStreamGetter = member.isGetter && getters.contains(memberName);
      final isWatch =
          !member.isGetter &&
          !member.isSetter &&
          memberName == 'watch$capitalized' &&
          (member.parameters?.parameters.isEmpty ?? false);
      final argument = member.returnType == null ? null : _streamArgumentOf(member.returnType!);
      if ((isStreamGetter || isWatch) && argument != null && argument.toSource() == type.toSource()) {
        return ValueStreamPair._(value: value, stream: member, type: type.toSource());
      }
    }
    return null;
  }

  static TypeAnnotation? _streamArgumentOf(TypeAnnotation type) {
    if (type is! NamedType || type.name.lexeme != 'Stream') return null;
    final arguments = type.typeArguments?.arguments;
    return arguments != null && arguments.length == 1 ? arguments.first : null;
  }
}
