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
import 'package:fiber_services_lints/src/analysis/logs/log_groups.dart';
import 'package:fiber_services_lints/src/analysis/naming/snake_case.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_names.dart';

/// The group of log messages of a file of services, with the name and the
/// tag it takes from the service of the file.
///
/// For the contract `<X>Service`, the group is `<X>Logs` and its tag is
/// `<X>` in snake case, so the logs of a service read the same in the code,
/// in the console and in the database, and `log.<x>` writes them:
///
/// ```dart
/// @LogMessages(tag: 'launch_counter')
/// abstract final class LaunchCounterLogs { ... }
///
/// abstract interface class LaunchCounterService { ... }
/// ```
///
/// A service read as itself, with no contract, gives its own name.
final class ServiceLogGroup {
  /// The group.
  final ClassDeclaration group;

  /// The name of the service, its contract or itself when it has none, such
  /// as `SyncService`.
  final String owner;

  /// The name the group takes, such as `SyncLogs`.
  final String name;

  /// The tag the group takes, such as `sync`.
  final String tag;

  const ServiceLogGroup._({required this.group, required this.owner, required this.name, required this.tag});

  /// The first group of [unit], with the names of the first service of
  /// [unit], or null when [unit] has no group or no service.
  ///
  /// A second group is left to `log_messages_in_service`.
  static ServiceLogGroup? of(CompilationUnit unit) {
    final group = LogGroups.of(unit).firstOrNull;
    final service = ServiceDeclaration.inUnit(unit).firstOrNull;
    if (group == null || service == null) return null;
    final owner = service.contract?.name ?? service.name.lexeme;
    final base = owner.endsWith(ServiceNames.suffix)
        ? owner.substring(0, owner.length - ServiceNames.suffix.length)
        : owner;
    if (base.isEmpty) return null;
    return ServiceLogGroup._(group: group, owner: owner, name: '${base}Logs', tag: SnakeCase.of(base));
  }

  /// The literal of the tag of the group, `'sync'` of
  /// `@LogMessages(tag: 'sync')`, or null when it is not written as a plain
  /// string.
  SimpleStringLiteral? get tagLiteral {
    for (final meta in group.metadata) {
      if (meta.name.name != LogGroups.annotation) continue;
      for (final argument in meta.arguments?.arguments ?? const <Argument>[]) {
        if (argument is NamedArgument && argument.name.lexeme == 'tag') {
          final value = argument.argumentExpression;
          return value is SimpleStringLiteral ? value : null;
        }
      }
    }
    return null;
  }

  /// Whether the group is named [name].
  bool get isNamed => group.namePart.typeName.lexeme == name;

  /// Whether the group has the tag [tag], or a tag that is not a plain
  /// string, which is left alone.
  bool get isTagged {
    final literal = tagLiteral;
    return literal == null || literal.value == tag;
  }
}
