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
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';

/// The groups of log messages of a file, the classes annotated with
/// `@Log`, and where they belong in the file of a service.
///
/// A service writes its logs, so its group sits in its file, above its
/// contract, and the file reads as the messages, the contract, then its
/// implementations:
///
/// ```dart
/// part '../../gen/log/cloud/sync_service.g.dart';
///
/// @Log(tag: 'sync')
/// abstract final class SyncLogs { ... }
///
/// abstract interface class SyncService { ... }
///
/// @Service()
/// final class SyncServiceImpl extends ServiceImpl implements SyncService { ... }
/// ```
abstract final class LogGroups {
  /// The name of the annotation of a group, exported by `fiber_services`.
  static const String annotation = 'Log';

  /// The name of the annotation of a group up to fiber_log 1, still read in
  /// a package that has not moved to fiber_log 2.
  static const String legacyAnnotation = 'LogMessages';

  /// The classes of [unit] annotated with `@Log`, in the order of
  /// the file.
  static List<ClassDeclaration> of(CompilationUnit unit) => <ClassDeclaration>[
    for (final member in unit.declarations)
      if (member is ClassDeclaration && member.metadata.any(isGroup)) member,
  ];

  /// The first contract or service declared in [unit], which its group of
  /// log messages goes above, or null when [unit] declares no service.
  static ClassDeclaration? anchorOf(CompilationUnit unit) {
    final elements = <Element>[];
    for (final service in ServiceDeclaration.inUnit(unit)) {
      final contract = service.contract;
      if (contract != null) {
        elements.add(contract);
      }
      final element = service.node.declaredFragment?.element;
      if (element != null) {
        elements.add(element);
      }
    }
    for (final member in unit.declarations) {
      if (member is ClassDeclaration && elements.contains(member.declaredFragment?.element)) return member;
    }
    return null;
  }

  /// Whether [meta] is `@Log`, or the `@Log` of fiber_log 1, also
  /// when written through an import prefix.
  static bool isGroup(Annotation meta) {
    final element = meta.element;
    final type = element is ConstructorElement ? element.enclosingElement.name : null;
    final written = switch (meta.name) {
      PrefixedIdentifier(:final identifier) => identifier.name,
      final Identifier identifier => identifier.name,
    };
    final name = type ?? written;
    return name == annotation || name == legacyAnnotation;
  }
}
