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

/// What the rules of the services know of the streams of `dart:async`: a
/// stream, a subscription to one, and the methods that give another stream
/// of the same events.
///
/// ```dart
/// StreamTypes.isListen(node); // true for `_user.stream.listen(onUser)`
/// StreamTypes.isSubscription(type); // true for a `StreamSubscription<User>?`
/// ```
abstract final class StreamTypes {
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
  static bool isStream({required String name, required DartType? type}) => name == 'stream' && _isStreamType(type);

  /// Whether [node] subscribes to a stream: `listen` called on a `Stream`.
  static bool isListen(MethodInvocation node) =>
      node.methodName.name == 'listen' && _isStreamType(node.realTarget?.staticType);

  /// Whether [type] is a `StreamSubscription` of `dart:async`, nullable or
  /// not.
  static bool isSubscription(DartType? type) =>
      type is InterfaceType && type.element.name == 'StreamSubscription' && type.element.library.isDartAsync;

  static bool _isStreamType(DartType? type) {
    if (type is! InterfaceType) return false;
    return type.isDartAsyncStream || type.allSupertypes.any((supertype) => supertype.isDartAsyncStream);
  }
}
