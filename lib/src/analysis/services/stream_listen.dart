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

/// A subscription to a stream, `stream.listen(handler)`, and the name of
/// the method of the extension that holds it: `listenTo` and what the
/// stream gives.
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
/// [steps] is named after the stream before them:
/// `events.payments.paymentSucceeded.where(...).listen(...)` gives
/// `listenToPaymentSucceeded`.
abstract final class StreamListen {
  /// The start of the name of a method that subscribes to a stream.
  static const String prefix = 'listenTo';

  /// The methods of `Stream` that give another stream of the same events,
  /// so that a `listen` after them is named after the stream before them.
  static const List<String> steps = <String>[
    'asBroadcastStream',
    'cast',
    'distinct',
    'handleError',
    'map',
    'skip',
    'skipWhile',
    'take',
    'takeWhile',
    'timeout',
    'where',
    'whereType',
  ];

  /// Whether a property [name] of [type] is the stream of an observable,
  /// `.stream`.
  static bool isStream(String name, DartType? type) => name == 'stream' && _isStreamType(type);

  /// Whether [node] subscribes to a stream: `listen` called on a `Stream`.
  static bool isListen(MethodInvocation node) =>
      node.methodName.name == 'listen' && _isStreamType(node.realTarget?.staticType);

  /// Whether [type] is a `StreamSubscription` of `dart:async`, nullable or
  /// not.
  static bool isSubscription(DartType? type) =>
      type is InterfaceType && type.element.name == 'StreamSubscription' && type.element.library.isDartAsync;

  /// Whether [name] is the name of a method that subscribes to a stream,
  /// `listenTo` followed by a capital letter.
  static bool isListenerName(String name) =>
      name.length > prefix.length &&
      name.startsWith(prefix) &&
      name[prefix.length].toUpperCase() == name[prefix.length];

  /// The name of the method that holds [listen]: `listenTo` and the name of
  /// the stream, or of the observable whose `.stream` it is.
  static String nameOf(MethodInvocation listen) {
    var source = _withoutSteps(listen.realTarget);
    final streamOf = switch (source) {
      PropertyAccess(:final propertyName, :final target) when propertyName.name == 'stream' => target,
      PrefixedIdentifier(:final identifier, :final prefix) when identifier.name == 'stream' => prefix,
      _ => null,
    };
    if (streamOf != null) {
      source = streamOf;
    }
    return '$prefix${capitalized(_lastNameOf(source) ?? 'Stream')}';
  }

  /// [name] without its leading `_`, with a capital first letter.
  static String capitalized(String name) {
    final bare = name.replaceFirst(RegExp('^_+'), '');
    return bare.isEmpty ? bare : '${bare[0].toUpperCase()}${bare.substring(1)}';
  }

  static Expression? _withoutSteps(Expression? expression) {
    var current = expression;
    while (current is MethodInvocation && steps.contains(current.methodName.name) && current.realTarget != null) {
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

  static bool _isStreamType(DartType? type) {
    if (type is! InterfaceType) return false;
    return type.isDartAsyncStream || type.allSupertypes.any((supertype) => supertype.isDartAsyncStream);
  }
}
