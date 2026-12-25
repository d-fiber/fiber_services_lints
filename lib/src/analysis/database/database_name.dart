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
import 'package:fiber_lint/fiber_lint.dart';
import 'package:fiber_services_lints/src/analysis/text/indentation.dart';

/// A name of fiber_database written in an annotation: the `name` of a
/// `@Table` or of a `@DatabaseView`, or the name of a `@ColumnName`.
///
/// ```dart
/// final name = DatabaseName.of(annotation);
/// name?.what; // 'table'
/// name?.literal.value; // 'books'
/// ```
///
/// A table or a column may already hold rows on a device under its name,
/// so each kind says how a new name keeps the old one.
sealed class DatabaseName {
  /// The names SQLite and fiber_database accept, which may already name a
  /// table or a column on a device.
  static final RegExp stored = RegExp(r'^[a-z_][a-z0-9_]*$');

  /// The literal of the name.
  final SimpleStringLiteral literal;

  /// The annotation that holds [literal].
  final Annotation annotation;

  const DatabaseName._({required this.literal, required this.annotation});

  /// The name written in [meta], or null when [meta] is no annotation of
  /// fiber_database that names something, or does not write its name as a
  /// plain string.
  static DatabaseName? of(Annotation meta) {
    final element = meta.element;
    final type = element is ConstructorElement ? element.enclosingElement : element;
    final uri = type?.library?.uri;
    if (uri == null || !uri.isScheme('package') || uri.pathSegments.first != 'fiber_database') return null;
    final arguments = meta.arguments?.arguments ?? const <Argument>[];
    return switch (type?.name) {
      'Table' => switch (_namedValueOf(arguments)) {
        final SimpleStringLiteral literal => NameOfTable._(literal: literal, annotation: meta),
        _ => null,
      },
      'DatabaseView' => switch (_namedValueOf(arguments)) {
        final SimpleStringLiteral literal => NameOfView._(literal: literal, annotation: meta),
        _ => null,
      },
      'ColumnName' => switch (arguments.where((argument) => argument is! NamedArgument).firstOrNull) {
        final SimpleStringLiteral literal => NameOfColumn._(literal: literal, annotation: meta),
        _ => null,
      },
      _ => null,
    };
  }

  /// What the name names, such as `table`.
  String get what;

  /// Whether the name may already name a table or a column on a device:
  /// the build of fiber_database accepted it.
  bool get isMaybeStored => stored.hasMatch(literal.value);

  /// Whether the old name of what this name names is already kept, so that
  /// a second rename is left for the developer.
  bool get isRenamedAlready;

  /// The edit that keeps [old] as the name the next version renames from,
  /// in the file of [content], or null when there is nothing to keep.
  TextEdit? keepingOldName({required String old, required String content});

  static Expression? _namedValueOf(List<Argument> arguments) => arguments
      .whereType<NamedArgument>()
      .where((argument) => argument.name.lexeme == 'name')
      .firstOrNull
      ?.argumentExpression;
}

/// The `name` of a `@Table`, which keeps its old name in `renamedFrom`.
final class NameOfTable extends DatabaseName {
  const NameOfTable._({required super.literal, required super.annotation}) : super._();

  @override
  String get what => 'table';

  @override
  bool get isRenamedAlready =>
      annotation.arguments?.arguments.any(
        (argument) => argument is NamedArgument && argument.name.lexeme == 'renamedFrom',
      ) ??
      false;

  @override
  TextEdit keepingOldName({required String old, required String content}) =>
      Insertion(offset: literal.end, text: ", renamedFrom: '$old'");
}

/// The `name` of a `@DatabaseView`, which holds no rows: a new name keeps
/// nothing.
final class NameOfView extends DatabaseName {
  const NameOfView._({required super.literal, required super.annotation}) : super._();

  @override
  String get what => 'view';

  @override
  bool get isMaybeStored => false;

  @override
  bool get isRenamedAlready => false;

  @override
  TextEdit? keepingOldName({required String old, required String content}) => null;
}

/// The name of a `@ColumnName`, which keeps its old name in a
/// `@RenamedFrom` below it.
final class NameOfColumn extends DatabaseName {
  const NameOfColumn._({required super.literal, required super.annotation}) : super._();

  @override
  String get what => 'column';

  @override
  bool get isRenamedAlready => switch (annotation.parent) {
    final AnnotatedNode field => field.metadata.any(
      (meta) => switch (meta.name) {
        PrefixedIdentifier(:final identifier) => identifier.name == 'RenamedFrom',
        final Identifier identifier => identifier.name == 'RenamedFrom',
      },
    ),
    _ => false,
  };

  @override
  TextEdit keepingOldName({required String old, required String content}) {
    final indent = Indentation.of(content: content, offset: annotation.offset);
    return Insertion(offset: annotation.end, text: "\n$indent@RenamedFrom('$old')");
  }
}
