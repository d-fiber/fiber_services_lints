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

/// A name of fiber_database written in an annotation: the `name` of a
/// `@Table` or of a `@DatabaseView`, or the name of a `@ColumnName`.
///
/// ```dart
/// final name = DatabaseName.of(annotation);
/// name?.kind; // DatabaseNameKind.table
/// name?.literal.value; // 'books'
/// ```
final class DatabaseName {
  /// What the name names.
  final DatabaseNameKind kind;

  /// The literal of the name.
  final SimpleStringLiteral literal;

  /// The annotation that holds [literal].
  final Annotation annotation;

  const DatabaseName._({required this.kind, required this.literal, required this.annotation});

  /// The names SQLite and fiber_database accept, which may already name a
  /// table or a column on a device.
  static final RegExp stored = RegExp(r'^[a-z_][a-z0-9_]*$');

  /// The name written in [meta], or null when [meta] is no annotation of
  /// fiber_database that names something, or does not write its name as a
  /// plain string.
  static DatabaseName? of(Annotation meta) {
    final element = meta.element;
    final type = element is ConstructorElement ? element.enclosingElement : element;
    final uri = type?.library?.uri;
    if (uri == null || !uri.isScheme('package') || uri.pathSegments.first != 'fiber_database') return null;
    final kind = switch (type?.name) {
      'Table' => DatabaseNameKind.table,
      'DatabaseView' => DatabaseNameKind.view,
      'ColumnName' => DatabaseNameKind.column,
      _ => null,
    };
    if (kind == null) return null;
    for (final argument in meta.arguments?.arguments ?? const <Argument>[]) {
      final isName = kind == DatabaseNameKind.column
          ? argument is! NamedArgument
          : argument is NamedArgument && argument.name.lexeme == 'name';
      if (!isName) continue;
      final value = argument is NamedArgument ? argument.argumentExpression : argument;
      return value is SimpleStringLiteral ? DatabaseName._(kind: kind, literal: value, annotation: meta) : null;
    }
    return null;
  }

  /// Whether the name may already name a table or a column on a device:
  /// the build of fiber_database accepted it.
  bool get isMaybeStored => kind != DatabaseNameKind.view && stored.hasMatch(literal.value);
}

/// What a [DatabaseName] names.
enum DatabaseNameKind {
  /// The `name` of a `@Table`.
  table,

  /// The `name` of a `@DatabaseView`.
  view,

  /// The name of a `@ColumnName`.
  column,
}
