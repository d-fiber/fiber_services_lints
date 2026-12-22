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
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_names.dart';

/// The split of a services package between `lib/src/`, which holds the
/// services, and `lib/models/`, which holds everything they exchange: the
/// models, enums, ids, errors, events, tables and preferences.
///
/// A file of `lib/src/` keeps what a file of services declares: its
/// constants, its group of log messages, its group of analytics events, its contract, its implementations
/// and the extension of each one, plus its private helpers, its jobs and
/// its events.
/// Every other public declaration is a model.
///
/// ```dart
/// // lib/src/tasks/task_service.dart
/// const int _maxTitle = 120; // stays
/// abstract interface class TaskService { ... } // stays
/// final class Task { ... } // a model: lib/models/tasks/task.dart
/// ```
abstract final class ModelsFolder {
  /// The folder of the models, from the root of the package.
  static const String path = 'lib/models/';

  /// The name of the class every job extends, exported by `fiber_services`.
  static const String jobTask = 'JobTask';

  /// The public declarations of [unit], a file of `lib/src/`, that belong
  /// in `lib/models/`, in the order of the file. An enum of a file of
  /// services stays, since only that file reads it.
  static List<CompilationUnitMember> modelsIn(CompilationUnit unit) {
    final kept = <Element>[
      for (final service in ServiceDeclaration.inUnit(unit)) ...<Element>[service.element, ?service.contract],
    ];
    final groups = [...LogGroups.of(unit), ...AnalyticsGroups.of(unit)];
    final isServiceFile = kept.isNotEmpty;
    return <CompilationUnitMember>[
      for (final declaration in unit.declarations)
        if (!(isServiceFile && declaration is EnumDeclaration) &&
            !_isKept(declaration: declaration, kept: kept, groups: groups))
          declaration,
    ];
  }

  /// The services and the contracts of services declared in [unit], a file
  /// of `lib/models/`: a class marked `@Service()` or extending
  /// `ServiceImpl`, and an abstract class whose name ends with `Service`.
  static List<ClassDeclaration> servicesIn(CompilationUnit unit) => <ClassDeclaration>[
    for (final declaration in unit.declarations)
      if (declaration is ClassDeclaration && (ServiceDeclaration.of(declaration) != null || _isContract(declaration)))
        declaration,
  ];

  /// The name of [declaration], where a diagnostic about it goes: the first
  /// variable of a top-level variable, the keyword of an unnamed extension.
  static Token nameOf(CompilationUnitMember declaration) => switch (declaration) {
    TopLevelVariableDeclaration(:final variables) => variables.variables.first.name,
    ClassDeclaration(:final namePart) => namePart.typeName,
    EnumDeclaration(:final namePart) => namePart.typeName,
    ExtensionTypeDeclaration(:final namePart) => namePart.typeName,
    ExtensionDeclaration(:final name, :final extensionKeyword) => name ?? extensionKeyword,
    MixinDeclaration(:final name) => name,
    FunctionDeclaration(:final name) => name,
    TypeAlias(:final name) => name,
    _ => declaration.beginToken,
  };

  static bool _isKept({
    required CompilationUnitMember declaration,
    required List<Element> kept,
    required List<ClassDeclaration> groups,
  }) {
    if (declaration is TopLevelVariableDeclaration) {
      final variables = declaration.variables;
      return variables.isConst || variables.isFinal || _isPrivate(declaration);
    }
    if (_isPrivate(declaration)) return true;
    if (declaration is ExtensionDeclaration) {
      return declaration.name == null || kept.contains(declaration.onClause?.extendedType.type?.element);
    }
    if (kept.contains(declaration.declaredFragment?.element)) return true;
    if (declaration is! ClassDeclaration) return false;
    return groups.contains(declaration) ||
        _isContract(declaration) ||
        _isJob(declaration) ||
        EventDeclaration.of(declaration) != null;
  }

  static bool _isPrivate(CompilationUnitMember declaration) => nameOf(declaration).lexeme.startsWith('_');

  static bool _isContract(ClassDeclaration declaration) {
    final element = declaration.declaredFragment?.element;
    final isAbstract = element != null && (element.isAbstract || element.isInterface);
    return isAbstract && declaration.namePart.typeName.lexeme.endsWith(ServiceNames.suffix);
  }

  static bool _isJob(ClassDeclaration declaration) {
    final element = declaration.declaredFragment?.element;
    if (element == null) return false;
    return element.allSupertypes.any(
      (type) => type.element.name == jobTask && ServiceDeclaration.isFromFiberServices(type.element),
    );
  }
}
