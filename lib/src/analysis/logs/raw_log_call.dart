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

/// A call that writes a free text in the logs, `log.info(message: ...)` or
/// `Logan.info(message: ...)`, rather than a typed message of a
/// `@Log` group.
///
/// ```dart
/// RawLogCall.of(invocation)?.severity; // 'info'
/// ```
final class RawLogCall {
  /// The methods of `LogWriter` and `Log` that write a free text, with the
  /// annotation of a typed message of the same severity; `log` takes its
  /// severity as an argument, so it has none.
  static const Map<String, String?> severities = <String, String?>{
    'trace': 'TraceLog',
    'debug': 'DebugLog',
    'info': 'InfoLog',
    'warning': 'WarningLog',
    'error': 'ErrorLog',
    'fatal': 'FatalLog',
    'log': null,
  };

  /// The call.
  final MethodInvocation node;

  /// Whether it is a static call of `Log`, rather than a call of a writer.
  final bool isStatic;

  const RawLogCall._({required this.node, required this.isStatic});

  /// The call of [node], or null when it is not a raw log.
  static RawLogCall? of(MethodInvocation node) {
    if (!severities.containsKey(node.methodName.name)) return null;
    final target = node.target;
    if (target is SimpleIdentifier) {
      final element = target.element;
      if (element is ClassElement && _loggers.contains(element.name) && _isFromFiberLog(element)) {
        return RawLogCall._(node: node, isStatic: true);
      }
    }
    final type = target?.staticType?.element;
    if (type is ClassElement && type.name == 'LogWriter' && _isFromFiberLog(type)) {
      return RawLogCall._(node: node, isStatic: false);
    }
    return null;
  }

  /// The severity, the name of the method, such as `info`.
  String get severity => node.methodName.name;

  /// The annotation of a typed message of the same severity, such as
  /// `InfoLog`, or null for `log`.
  String? get annotation => severities[severity];

  /// The class of the static logger: `Logan` of fiber_log 2, `Log` up to
  /// fiber_log 1.
  static const List<String> _loggers = <String>['Logan', 'Log'];

  static bool _isFromFiberLog(Element element) =>
      element.library?.firstFragment.source.uri.toString().startsWith('package:fiber_log/') ?? false;
}
