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
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:fiber_services_lints/src/analysis/services/implementation_members.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_listen.dart';
import 'package:fiber_services_lints/src/analysis/services/stream_listen.dart';

/// A field of a service that keeps a subscription to a stream, and what it
/// breaks of the shape `service_stream_subscription_field` asks: private,
/// named `_<what>Sub`, nullable, neither `late` nor `final`, and declared
/// last in the class.
///
/// ```dart
/// @Service()
/// final class SyncServiceImpl extends ServiceImpl implements SyncService {
///   ...
///   @override
///   Future<void> dispose() => cancelSubscriptions();
///
///   StreamSubscription<NetworkState>? _networkSub;
/// }
/// ```
final class SubscriptionField {
  /// The shape of the name of a field that keeps a subscription.
  static final RegExp namePattern = RegExp(r'^_[a-z][A-Za-z0-9]*Sub$');

  /// The declaration of the field.
  final FieldDeclaration declaration;

  /// Its variable.
  final VariableDeclaration variable;

  /// The name it takes, such as `_networkSub`.
  final String expectedName;

  /// What it breaks, as a diagnostic says it, empty when nothing.
  final List<String> problems;

  const SubscriptionField._({
    required this.declaration,
    required this.variable,
    required this.expectedName,
    required this.problems,
  });

  /// The fields of [service], declared in [unit], that keep a subscription.
  static List<SubscriptionField> of({required ServiceDeclaration service, required CompilationUnit unit}) {
    final members = ImplementationMembers.of(service: service, unit: unit);
    if (members == null) return const <SubscriptionField>[];
    final listens = ServiceListen.of(service: service, unit: unit);
    final fields = <SubscriptionField>[];
    final all = members.members;
    for (final member in all) {
      if (member is! FieldDeclaration || !members.isSubscription(member)) continue;
      final index = all.indexOf(member);
      final below = <ClassMember>[
        for (final other in all.skip(index + 1))
          if (other is! FieldDeclaration || !members.isSubscription(other)) other,
      ];
      for (final variable in member.fields.variables) {
        final element = variable.declaredFragment?.element;
        final name = variable.name.lexeme;
        final expected = _expectedNameOf(name: name, element: element, listens: listens);
        final problems = <String>[
          if (!namePattern.hasMatch(name)) "is not named '$expected'",
          if (element?.type.nullabilitySuffix != NullabilitySuffix.question) 'is not nullable',
          if (member.fields.lateKeyword != null) 'is late',
          if (member.fields.isFinal) 'is final',
          if (below.isNotEmpty) "is declared above '${ImplementationMembers.nameOf(below.first).lexeme}'",
        ];
        fields.add(
          SubscriptionField._(declaration: member, variable: variable, expectedName: expected, problems: problems),
        );
      }
    }
    return fields;
  }

  static String _expectedNameOf({
    required String name,
    required Element? element,
    required List<ServiceListen> listens,
  }) {
    if (namePattern.hasMatch(name)) return name;
    for (final listen in listens) {
      if (element != null && listen.field == element) {
        final what = StreamListen.nameOf(listen.node).substring(StreamListen.prefix.length);
        return '_${what[0].toLowerCase()}${what.substring(1)}Sub';
      }
    }
    final bare = StreamListen.capitalized(name).replaceFirst(RegExp(r'(Subscription|Sub)$'), '');
    if (bare.isEmpty) return '_streamSub';
    return '_${bare[0].toLowerCase()}${bare.substring(1)}Sub';
  }
}
