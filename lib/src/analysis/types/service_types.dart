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

import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/dart/element/type.dart';

/// What the rules of the services know of the types a service handles: the
/// observables that can be changed, the preferences, and the rows of the
/// tables.
///
/// A type is told by its name and its package, so that a class of the app
/// with the same name is never taken for one of Fiber:
///
/// ```dart
/// ServiceTypes.isWritable(type); // true for an ObservableBoolean or a PreferenceBoolean
/// ServiceTypes.valueOf(type); // 'bool' for both
/// ```
abstract final class ServiceTypes {
  /// The package of `Observable` and `MutableObservable`.
  static const String observablePackage = 'fiber_observable';

  /// The package of the preferences.
  static const String preferencesPackage = 'fiber_services';

  /// The package of the `@Table` annotation.
  static const String databasePackage = 'fiber_database';

  /// Whether [type] is an observable that can be changed: a
  /// `MutableObservable`, such as an `ObservableBoolean`, or a preference,
  /// such as a `PreferenceBoolean`, whose `set` changes what every reader
  /// sees.
  static bool isWritable(DartType? type) => isMutableObservable(type) || isPreference(type);

  /// Whether [type] is a `MutableObservable` or one of its subclasses.
  static bool isMutableObservable(DartType? type) =>
      _isOrExtends(type: type, name: 'MutableObservable', package: observablePackage);

  /// Whether [type] is an `Observable`, read-only or not, that a reader
  /// follows: its `value` now and its `stream` of changes.
  static bool isObservable(DartType? type) => _isOrExtends(type: type, name: 'Observable', package: observablePackage);

  /// The observable that keeps a value of [type], as written in a
  /// declaration, such as `ObservableIntOrNull` for `int?` or
  /// `ObservableList<Task>` for `List<Task>`.
  static String observableFor(DartType type) {
    final isNullable = type.nullabilitySuffix == NullabilitySuffix.question;
    final orNull = isNullable ? 'OrNull' : '';
    final arguments = type is InterfaceType ? type.typeArguments : const <DartType>[];
    final written = type is InterfaceType
        ? <String>[for (final argument in arguments) argument.getDisplayString()].join(', ')
        : '';
    final element = type.element;
    final name = element?.name;
    return switch (name) {
      'bool' => 'ObservableBoolean$orNull',
      'int' => 'ObservableInt$orNull',
      'double' => 'ObservableDouble$orNull',
      'num' => 'ObservableNum$orNull',
      'String' => 'ObservableString$orNull',
      'List' || 'Set' || 'Map' when element?.library?.isDartCore ?? false => 'Observable$name<$written>',
      _ when element is EnumElement => 'ObservableEnum$orNull<$name>',
      _ => 'ObservableObject$orNull<${type.getDisplayString().replaceFirst(RegExp(r'\?$'), '')}>',
    };
  }

  /// Whether [type] is a `Preference` of `fiber_services` or one of its
  /// subclasses.
  static bool isPreference(DartType? type) => _isOrExtends(type: type, name: 'Preference', package: preferencesPackage);

  /// The type of the values of the observable [type], as written, such as
  /// `bool` for an `ObservableBoolean`, or null when [type] is not an
  /// observable.
  static String? valueOf(DartType type) {
    if (type is! InterfaceType) return null;
    final observable = <InterfaceType>[
      type,
      ...type.allSupertypes,
    ].where((candidate) => _is(element: candidate.element, name: 'Observable', package: observablePackage)).firstOrNull;
    final arguments = observable?.typeArguments;
    if (arguments == null || arguments.length != 1) return null;
    return arguments.first.getDisplayString();
  }

  /// Whether [element] is a row of a table: a class annotated with
  /// `@Table`.
  static bool isTableRow(Element element) => element.metadata.annotations.any((annotation) {
    final annotated = annotation.element;
    final type = annotated is ConstructorElement ? annotated.enclosingElement : annotated;
    return type != null && _is(element: type, name: 'Table', package: databasePackage);
  });

  /// Whether [element] holds preferences: a class with a static field that
  /// is a preference, such as an `AppPreferences` class.
  static bool isPreferenceHolder(Element element) =>
      element is InterfaceElement && element.fields.any((field) => field.isStatic && isPreference(field.type));

  /// Whether [type] holds something that can be released, a value with a
  /// `close()`, `cancel()` or `dispose()` that takes no argument, such as a
  /// database or a client: a service keeps it in a field as it is.
  static bool isResource(DartType? type) {
    if (type is! InterfaceType) return false;
    return <InterfaceType>[type, ...type.allSupertypes].any(
      (candidate) => const <String>['close', 'cancel', 'dispose'].any((release) {
        final method = candidate.getMethod(release);
        return method != null && !method.isStatic && method.formalParameters.every((parameter) => parameter.isOptional);
      }),
    );
  }

  static bool _isOrExtends({required DartType? type, required String name, required String package}) {
    if (type is! InterfaceType) return false;
    return _is(element: type.element, name: name, package: package) ||
        type.allSupertypes.any((supertype) => _is(element: supertype.element, name: name, package: package));
  }

  static bool _is({required Element element, required String name, required String package}) {
    if (element.name != name) return false;
    final uri = element.library?.uri;
    return uri != null && uri.isScheme('package') && uri.pathSegments.first == package;
  }
}
