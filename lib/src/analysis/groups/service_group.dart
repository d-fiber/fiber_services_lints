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
import 'package:fiber_services_lints/src/analysis/analytics/analytics_groups.dart';
import 'package:fiber_services_lints/src/analysis/logs/log_groups.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_names.dart';
import 'package:fiber_services_lints/src/analysis/text/letter_case.dart';

/// The group a file of services declares for its service, with the name and
/// the tag it takes from that service: its group of log messages or its
/// group of analytics events.
///
/// For the contract `<X>Service`, the group is `<X>Logs` or
/// `<X>Analytics` and its tag is `<X>` in snake case, so what the service
/// writes reads the same in the code, in the console and in the database:
///
/// ```dart
/// @Log(tag: 'launch_counter')
/// abstract final class LaunchCounterLogs { ... }
///
/// @Analytics(tag: 'launch_counter')
/// abstract final class LaunchCounterAnalytics { ... }
///
/// abstract interface class LaunchCounterService { ... }
/// ```
///
/// A service read as itself, with no contract, gives its own name.
sealed class ServiceGroup {
  /// The group.
  final ClassDeclaration group;

  /// The name of the service, its contract or itself when it has none, such
  /// as `SyncService`.
  final String owner;

  /// [owner] without `Service`, such as `Sync`.
  final String base;

  const ServiceGroup._({required this.group, required this.owner, required this.base});

  /// The getter the build gives a group of [tag]: [tag] in lowerCamelCase,
  /// so `launch_counter` gives `launchCounter`.
  static String getterOf(String tag) {
    final words = tag.split('_').where((word) => word.isNotEmpty).toList();
    return <String>[
      for (var i = 0; i < words.length; i++) i == 0 ? words[i] : '${words[i][0].toUpperCase()}${words[i].substring(1)}',
    ].join();
  }

  /// The word the name of the group ends with, such as `Logs`.
  String get suffix;

  /// Whether [meta] is the annotation of a group of this kind.
  bool isGroupAnnotation(Annotation meta);

  /// The name the group takes, such as `SyncLogs`.
  String get name => '$base$suffix';

  /// The tag the group takes, such as `sync`.
  String get tag => LetterCase.snakeCaseOf(base);

  /// The getter of the group once it has the tag [tag], such as `sync`.
  String get getter => getterOf(tag);

  /// The literal of the tag of the group, `'sync'` of `@Log(tag: 'sync')`,
  /// or null when it is not written as a plain string.
  SimpleStringLiteral? get tagLiteral {
    for (final meta in group.metadata) {
      if (!isGroupAnnotation(meta)) continue;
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

  /// The name of the first service of [unit], its contract or itself, or
  /// null when [unit] declares no service.
  static String? _ownerOf(CompilationUnit unit) {
    final service = ServiceDeclaration.inUnit(unit).firstOrNull;
    return service == null ? null : service.contract?.name ?? service.name.lexeme;
  }

  /// [owner] without its `Service` suffix.
  static String _baseOf(String owner) =>
      owner.endsWith(ServiceNames.suffix) ? owner.substring(0, owner.length - ServiceNames.suffix.length) : owner;
}

/// The group of log messages of a file of services, `@Log`, written with
/// `log.<x>`.
final class ServiceLogGroup extends ServiceGroup {
  const ServiceLogGroup._({required super.group, required super.owner, required super.base}) : super._();

  /// The first group of [unit], with the names of the first service of
  /// [unit], or null when [unit] has no group or no service.
  ///
  /// A second group is left to `log_messages_in_service`.
  static ServiceLogGroup? of(CompilationUnit unit) {
    final group = LogGroups.of(unit).firstOrNull;
    final owner = ServiceGroup._ownerOf(unit);
    if (group == null || owner == null) return null;
    final base = ServiceGroup._baseOf(owner);
    return base.isEmpty ? null : ServiceLogGroup._(group: group, owner: owner, base: base);
  }

  @override
  String get suffix => 'Logs';

  @override
  bool isGroupAnnotation(Annotation meta) => LogGroups.isGroup(meta);
}

/// The group of analytics events of a file of services, `@Analytics`, sent
/// with `analytika.<x>`.
final class ServiceAnalyticsGroup extends ServiceGroup {
  const ServiceAnalyticsGroup._({required super.group, required super.owner, required super.base}) : super._();

  /// The first group of [unit], with the names of the first service of
  /// [unit], or null when [unit] has no group or no service.
  ///
  /// A second group is left to `analytics_in_service`.
  static ServiceAnalyticsGroup? of(CompilationUnit unit) {
    final group = AnalyticsGroups.of(unit).firstOrNull;
    final owner = ServiceGroup._ownerOf(unit);
    if (group == null || owner == null) return null;
    final base = ServiceGroup._baseOf(owner);
    return base.isEmpty ? null : ServiceAnalyticsGroup._(group: group, owner: owner, base: base);
  }

  @override
  String get suffix => 'Analytics';

  @override
  bool isGroupAnnotation(Annotation meta) => AnalyticsGroups.isGroup(meta);
}
