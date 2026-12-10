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
import 'package:fiber_services_lints/src/analysis/logs/log_groups.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';

/// What a declaration of a file of services is, in the order the file
/// declares them: its constants, its log messages, its contract, then its
/// implementations.
enum ServicePart {
  /// A top-level `const` or `final` variable.
  constant('a constant'),

  /// A class annotated with `@LogMessages`.
  logMessages('a group of log messages'),

  /// The contract of a service of the file.
  contract('the contract'),

  /// A service, an implementation of its contract.
  implementation('an implementation');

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

  /// The [declaration], of the [part], written below [above], of the [abovePart].
  const MisplacedDeclaration({
    required this.declaration,
    required this.part,
    required this.above,
    required this.abovePart,
  });

  /// The name of [declaration], where a diagnostic goes.
  Token get name => ServiceFileLayout.nameOf(declaration);
}

/// The order of a file of services: its constants first, then its group of
/// log messages, its contract, and its implementations last. The other
/// declarations of the file, such as an enum its logs use, are not ordered.
///
/// ```dart
/// const Duration _timeout = Duration(seconds: 10);
///
/// @LogMessages(tag: 'sync')
/// abstract final class SyncLogs { ... }
///
/// abstract interface class SyncService { ... }
///
/// @Service()
/// final class SyncServiceImpl extends ServiceImpl implements SyncService { ... }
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
    return misplaced;
  }

  /// The name of [declaration]: the first variable of a top-level variable.
  static Token nameOf(CompilationUnitMember declaration) => switch (declaration) {
    TopLevelVariableDeclaration(:final variables) => variables.variables.first.name,
    ClassDeclaration(:final namePart) => namePart.typeName,
    _ => declaration.beginToken,
  };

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
    if (declaration is! ClassDeclaration) return null;
    if (groups.contains(declaration)) return ServicePart.logMessages;
    final element = declaration.declaredFragment?.element;
    if (implementations.contains(element)) return ServicePart.implementation;
    if (contracts.contains(element)) return ServicePart.contract;
    return null;
  }
}
