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
import 'package:fiber_services_lints/src/analysis/text/letter_case.dart';
import 'package:fiber_services_lints/src/analysis/types/stream_types.dart';

/// The name of the method of the extension of a service that holds a
/// subscription to a stream, `stream.listen(handler)`: `listenTo` and what
/// the stream gives.
///
/// ```dart
/// extension on SyncServiceImpl {
///   void listenToNetwork() => _networkChanges = daemon.network.stream.listen(syncWhenOnline);
/// }
/// ```
///
/// `daemon.network.stream` gives `listenToNetwork`, `_user.stream` gives
/// `listenToUser`, and a field that is a stream, `_changes`, gives
/// `listenToChanges`. A `listen` after `where`, `map` or another of
/// [StreamTypes.steps] is named after the stream before them:
/// `events.payments.paymentSucceeded.where(...).listen(...)` gives
/// `listenToPaymentSucceeded`.
abstract final class ListenerName {
  /// The start of the name of a method that subscribes to a stream.
  static const String prefix = 'listenTo';

  /// Whether [name] is the name of a method that subscribes to a stream,
  /// `listenTo` followed by a capital letter.
  static bool matches(String name) =>
      name.length > prefix.length &&
      name.startsWith(prefix) &&
      name[prefix.length].toUpperCase() == name[prefix.length];

  /// The name of the method that holds [listen]: `listenTo` and the name of
  /// the stream, or of the observable whose `.stream` it is.
  static String of(MethodInvocation listen) {
    var source = _withoutSteps(listen.realTarget);
    final streamOf = switch (source) {
      PropertyAccess(:final propertyName, :final target) when propertyName.name == 'stream' => target,
      PrefixedIdentifier(:final identifier, :final prefix) when identifier.name == 'stream' => prefix,
      _ => null,
    };
    if (streamOf != null) {
      source = streamOf;
    }
    return '$prefix${LetterCase.capitalized(_lastNameOf(source) ?? 'Stream')}';
  }

  static Expression? _withoutSteps(Expression? expression) {
    var current = expression;
    while (current is MethodInvocation &&
        StreamTypes.steps.contains(current.methodName.name) &&
        current.realTarget != null) {
      current = current.realTarget;
    }
    return current;
  }

  static String? _lastNameOf(Expression? expression) => switch (expression) {
    SimpleIdentifier(:final name) => name,
    PrefixedIdentifier(:final identifier) => identifier.name,
    PropertyAccess(:final propertyName) => propertyName.name,
    MethodInvocation(:final methodName) => methodName.name,
    ParenthesizedExpression(:final expression) => _lastNameOf(expression),
    _ => null,
  };
}
