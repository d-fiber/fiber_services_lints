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
import 'package:analyzer/dart/element/element.dart';
import 'package:fiber_services_lints/src/analysis/analytics/analytics_groups.dart';
import 'package:fiber_services_lints/src/analysis/logs/log_groups.dart';
import 'package:fiber_services_lints/src/analysis/services/event_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/job_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';

/// What a declaration of a file of services is, in the order the file
/// declares them: its constants, its log messages, its analytics events,
/// its jobs, its events,
/// its contract, its implementation right below it, then the extension of
/// the implementation.
enum ServicePart {
  /// A top-level `const` or `final` variable.
  constant('a constant'),

  /// A class annotated with `@Log`.
  logMessages('a group of log messages'),

  /// A class annotated with `@Analytics`.
  analytics('a group of analytics events'),

  /// A job, a class annotated with `@Job` that extends `JobTask`.
  job('a job'),

  /// An event, a class annotated with `@Event`.
  event('an event'),

  /// The contract of a service of the file.
  contract('the contract'),

  /// A service, an implementation of its contract.
  implementation('an implementation'),

  /// The unnamed extension of the implementation, where its helpers live.
  helpers('the extension of the implementation'),

  /// Any other declaration, which is not ordered but never sits between a
  /// contract and its implementation.
  other('a declaration');

  /// How a diagnostic names the part.
  final String label;

  const ServicePart(this.label);
}

/// A declaration of a file of services written below one that comes after
/// it, with the first such declaration, which it moves above.
///
/// ```dart
/// final misplaced = ServiceFileLayout.misplacedIn(unit);
/// misplaced.first.part; // ServicePart.constant
/// misplaced.first.above.name.lexeme; // 'SyncLogs'
/// ```
final class MisplacedDeclaration {
  /// The declaration written too low.
  final CompilationUnitMember declaration;

  /// What [declaration] is.
  final ServicePart part;

  /// The first declaration above [declaration] that comes after it.
  final CompilationUnitMember above;

  /// What [above] is.
  final ServicePart abovePart;

  /// The contract [declaration] implements, when it is written away from
  /// it rather than out of order.
  final String? contract;

  /// The [declaration], of the [part], written below [above], of the [abovePart].
  const MisplacedDeclaration({
    required this.declaration,
    required this.part,
    required this.above,
    required this.abovePart,
    this.contract,
  });

  /// The name of [declaration], where a diagnostic goes.
  Token get name => ServiceFileLayout.nameOf(declaration);
}

/// The order of a file of services: its constants first, then its group of
/// log messages, its group of analytics events, its jobs, its events, its contract, its implementation right
/// below it, and the
/// unnamed extension of the implementation last. The other declarations of the file, such as an enum its
/// logs use, are not ordered, but never sit between the contract and its
/// implementation.
///
/// ```dart
/// const Duration _timeout = Duration(seconds: 10);
///
/// @Log(tag: 'sync')
/// abstract final class SyncLogs { ... }
///
/// @Job('upload_tasks')
/// final class UploadTasks extends JobTask { ... }
///
/// @Event('tasks_synced')
/// final class TasksSynced { ... }
///
/// abstract interface class SyncService { ... }
///
/// @Service()
/// final class SyncServiceImpl extends ServiceImpl implements SyncService { ... }
///
/// extension on SyncServiceImpl { ... }
/// ```
abstract final class ServiceFileLayout {
  /// The declarations of [unit] written below one that comes after them, in
  /// the order of the file; empty when [unit] declares no service.
  static List<MisplacedDeclaration> misplacedIn(CompilationUnit unit) {
    final services = ServiceDeclaration.inUnit(unit);
    if (services.isEmpty) return const <MisplacedDeclaration>[];
    final contracts = <Element>[for (final service in services) ?service.contract];
    final implementations = <Element>[for (final service in services) service.element];
    final groups = LogGroups.of(unit);
    final misplaced = <MisplacedDeclaration>[];
    final seen = <CompilationUnitMember>[];
    final seenParts = <ServicePart>[];
    for (final declaration in unit.declarations) {
      final part = _partOf(
        declaration: declaration,
        groups: groups,
        contracts: contracts,
        implementations: implementations,
      );
      if (part == null) continue;
      final index = seenParts.indexWhere((seenPart) => seenPart.index > part.index);
      if (index >= 0) {
        misplaced.add(
          MisplacedDeclaration(declaration: declaration, part: part, above: seen[index], abovePart: seenParts[index]),
        );
      }
      seen.add(declaration);
      seenParts.add(part);
    }
    final declarations = unit.declarations;
    for (final service in services) {
      final contract = service.contract;
      final contractIndex = declarations.indexWhere((entry) => entry.declaredFragment?.element == contract);
      final index = declarations.indexOf(service.node);
      if (contractIndex < 0 || index <= contractIndex + 1) continue;
      if (misplaced.any((entry) => entry.declaration == service.node)) continue;
      final between = declarations
          .sublist(contractIndex + 1, index)
          .where(
            (entry) =>
                !misplaced.any((other) => other.declaration == entry) &&
                !implementations.contains(entry.declaredFragment?.element),
          )
          .firstOrNull;
      if (between == null) continue;
      misplaced.add(
        MisplacedDeclaration(
          declaration: service.node,
          part: ServicePart.implementation,
          above: between,
          abovePart:
              _partOf(declaration: between, groups: groups, contracts: contracts, implementations: implementations) ??
              ServicePart.other,
          contract: contract?.name,
        ),
      );
    }
    return misplaced;
  }

  /// The name of [declaration]: the first variable of a top-level variable.
  static Token nameOf(CompilationUnitMember declaration) => switch (declaration) {
    TopLevelVariableDeclaration(:final variables) => variables.variables.first.name,
    ClassDeclaration(:final namePart) => namePart.typeName,
    ExtensionDeclaration(:final name?) => name,
    ExtensionDeclaration(:final extensionKeyword) => extensionKeyword,
    _ => declaration.beginToken,
  };

  /// How a diagnostic names [declaration]: its name, or `extension on X`
  /// for an unnamed extension.
  static String labelOf(CompilationUnitMember declaration) {
    if (declaration is ExtensionDeclaration && declaration.name == null) {
      return 'extension on ${declaration.onClause?.extendedType.toSource() ?? ''}';
    }
    return nameOf(declaration).lexeme;
  }

  static ServicePart? _partOf({
    required CompilationUnitMember declaration,
    required List<ClassDeclaration> groups,
    required List<Element> contracts,
    required List<Element> implementations,
  }) {
    if (declaration is TopLevelVariableDeclaration) {
      final variables = declaration.variables;
      return variables.isConst || variables.isFinal ? ServicePart.constant : null;
    }
    if (declaration is ExtensionDeclaration) {
      final extended = declaration.onClause?.extendedType.type?.element;
      return implementations.contains(extended) ? ServicePart.helpers : null;
    }
    if (declaration is! ClassDeclaration) return null;
    if (groups.contains(declaration)) return ServicePart.logMessages;
    if (declaration.metadata.any(AnalyticsGroups.isGroup)) return ServicePart.analytics;
    if (JobDeclaration.of(declaration) != null) return ServicePart.job;
    if (EventDeclaration.of(declaration) != null) return ServicePart.event;
    final element = declaration.declaredFragment?.element;
    if (implementations.contains(element)) return ServicePart.implementation;
    if (contracts.contains(element)) return ServicePart.contract;
    return null;
  }
}
