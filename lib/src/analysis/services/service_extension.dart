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
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_dart.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/text/member_source.dart';

/// The unnamed extension right below a service, where its helpers live,
/// and what a quick fix needs to write in it.
///
/// ```dart
/// @Service()
/// final class TaskServiceImpl extends ServiceImpl implements TaskService { ... }
///
/// extension on TaskServiceImpl {
///   void reload() { ... }
/// }
/// ```
final class ServiceExtension {
  /// The service the extension is on.
  final ServiceDeclaration service;

  /// The file of the service.
  final CompilationUnit unit;

  /// The text of [unit].
  final String content;

  /// The extension of [service], declared in [unit] whose text is [content].
  const ServiceExtension({required this.service, required this.unit, required this.content});

  /// The service of [unit] that [extension] is on, or null when it is on
  /// none of its services.
  static ServiceDeclaration? serviceOf({required CompilationUnit unit, required ExtensionDeclaration extension}) {
    final element = extension.onClause?.extendedType.type?.element;
    for (final declaration in unit.declarations) {
      if (declaration is ClassDeclaration && declaration.declaredFragment?.element == element) {
        return ServiceDeclaration.of(declaration);
      }
    }
    return null;
  }

  /// The unnamed extensions on the service declared in the file, wherever
  /// they are.
  List<ExtensionDeclaration> get declarations => <ExtensionDeclaration>[
    for (final declaration in unit.declarations)
      if (declaration is ExtensionDeclaration &&
          declaration.name == null &&
          declaration.onClause?.extendedType.type?.element == service.element)
        declaration,
  ];

  /// The methods, getters and setters of the unnamed extensions on the
  /// service.
  List<MethodDeclaration> get methods => <MethodDeclaration>[
    for (final declaration in declarations)
      if (declaration.body case final BlockClassBody body) ...body.members.whereType<MethodDeclaration>(),
  ];

  /// The unnamed extension on the service declared right below it, or null
  /// when there is none.
  ExtensionDeclaration? get below {
    final index = unit.declarations.indexOf(service.node);
    final next = index + 1 < unit.declarations.length ? unit.declarations[index + 1] : null;
    if (next is! ExtensionDeclaration || next.name != null) return null;
    return next.onClause?.extendedType.type?.element == service.element ? next : null;
  }

  /// Whether [element] is a member of an extension on the service, which an
  /// override calls.
  bool isMember(Element? element) {
    final owner = element?.enclosingElement;
    return owner is ExtensionElement && owner.extendedType.element == service.element;
  }

  /// [base] when it is free, else `run` followed by [base], or null when
  /// both are taken: a free name is one the file does not use, no
  /// supertype of the service declares, and [taken] does not hold.
  ///
  /// A name never ends with a number: `setVolume` taken by the contract
  /// gives `runSetVolume` to the helper, never `setVolume2`.
  String? freeName(String base, {List<String> taken = const <String>[]}) {
    final candidates = <String>[
      base,
      if (!base.startsWith('run')) 'run${base.isEmpty ? '' : base[0].toUpperCase() + base.substring(1)}',
    ];
    for (final name in candidates) {
      if (name.isNotEmpty && !_isTaken(name) && !taken.contains(name)) return name;
    }
    return null;
  }

  /// Writes [member], the text of a member indented by two spaces, at the
  /// end of the extension below the service, creating the extension when
  /// there is none.
  void addMember({required DartFileEditBuilder builder, required String member}) {
    final body = below?.body;
    if (body is BlockClassBody && body.members.isNotEmpty) {
      builder.addSimpleInsertion(MemberSource(content).lineStartOf(body.rightBracket.offset), '\n$member\n');
    } else if (body is BlockClassBody) {
      final bracket = body.leftBracket;
      builder.addSimpleReplacement(
        SourceRange(bracket.offset, body.rightBracket.end - bracket.offset),
        '{\n$member\n}',
      );
    } else {
      builder.addSimpleInsertion(service.node.end, '\n\nextension on ${service.name.lexeme} {\n$member\n}');
    }
  }

  /// Whether [name] is free: the file does not use it and no supertype of
  /// the service declares it.
  bool isFree(String name) => !_isTaken(name);

  bool _isTaken(String name) =>
      RegExp('(?<![\\w\$])${RegExp.escape(name)}(?![\\w\$])').hasMatch(content) ||
      service.element.allSupertypes.any(
        (type) => type.getMethod(name) != null || type.getGetter(name) != null || type.getSetter(name) != null,
      );
}
