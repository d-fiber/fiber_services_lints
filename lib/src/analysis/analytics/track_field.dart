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
import 'package:analyzer/dart/element/type.dart';

/// What the type of a parameter of a `@Track` is to the analytics.
enum TrackFieldKind {
  /// A number, a bool, an enum, an extension type over a number or a bool,
  /// or a `@Json` model of them, each nullable or not.
  accepted,

  /// A `String`, an extension type over one, or a `@Json` model that holds
  /// one: left to `analytics_no_personal_data`.
  text,

  /// Any other type, such as a `DateTime`, a `Duration` or a `List`.
  refused,
}

/// The rules of the parameters of a `@Track`, which the build of
/// `fiber_services` applies too: a field of an event is a count, a choice
/// or a flag, never a text nor anything that names a person.
///
/// ```dart
/// TrackField.kindOf(parameter.type); // TrackFieldKind.accepted
/// TrackField.personalWordOf('userEmail'); // 'email'
/// ```
abstract final class TrackField {
  /// The words that, as a whole word of a name in camelCase or snake_case,
  /// tell that it holds personal data. `card` counts only before `number`.
  static const List<String> personalWords = <String>[
    'email',
    'mail',
    'phone',
    'tel',
    'name',
    'address',
    'street',
    'city',
    'zip',
    'postal',
    'postcode',
    'country',
    'birth',
    'birthday',
    'dob',
    'age',
    'gender',
    'ssn',
    'iban',
    'bic',
    'cvv',
    'password',
    'pin',
    'token',
    'secret',
    'ip',
    'lat',
    'lng',
    'latitude',
    'longitude',
    'location',
    'position',
    'gps',
    'contact',
    'user',
    'device',
    'imei',
    'idfa',
    'advertising',
    'id',
    'ids',
    'uuid',
  ];

  /// What [type] is to the analytics.
  static TrackFieldKind kindOf(DartType type) {
    final erased = type.extensionTypeErasure;
    if (erased.isDartCoreString) return TrackFieldKind.text;
    if (_isScalar(erased)) {
      final isOverEnum = type is InterfaceType && type.element is ExtensionTypeElement && _isEnum(erased);
      return isOverEnum ? TrackFieldKind.refused : TrackFieldKind.accepted;
    }
    if (erased is InterfaceType && isJsonModel(erased.element)) {
      var kind = TrackFieldKind.accepted;
      for (final field in fieldsOf(erased.element)) {
        final fieldType = field.type.extensionTypeErasure;
        if (fieldType.isDartCoreString) {
          kind = TrackFieldKind.text;
        } else if (!_isScalar(fieldType)) {
          return TrackFieldKind.refused;
        }
      }
      return kind;
    }
    return TrackFieldKind.refused;
  }

  /// The word of [name] that tells it holds personal data, such as `email`
  /// of `userEmail`, or null when it holds none.
  static String? personalWordOf(String name) {
    final words = wordsOf(name);
    for (var index = 0; index < words.length; index++) {
      final word = words[index];
      if (personalWords.contains(word)) return word;
      if (word == 'card' && index + 1 < words.length && words[index + 1] == 'number') return 'card number';
    }
    return null;
  }

  /// The words of [name], in lowercase: `amountCents` and `amount_cents`
  /// give `[amount, cents]`.
  static List<String> wordsOf(String name) => name
      .replaceAllMapped(RegExp('([a-z0-9])([A-Z])'), (match) => '${match[1]}_${match[2]}')
      .split(RegExp('[^A-Za-z0-9]+'))
      .where((word) => word.isNotEmpty)
      .map((word) => word.toLowerCase())
      .toList();

  /// Whether [element] is annotated with `@Json`.
  static bool isJsonModel(InterfaceElement element) => element.metadata.annotations.any((annotation) {
    final annotated = annotation.element;
    return annotated is ConstructorElement && annotated.enclosingElement.name == 'Json';
  });

  /// The fields of the instances of [element], which its `toJson` writes.
  static List<FieldElement> fieldsOf(InterfaceElement element) => <FieldElement>[
    for (final field in element.fields)
      if (!field.isStatic && field.isOriginDeclaration) field,
  ];

  static bool _isScalar(DartType type) =>
      type.isDartCoreInt || type.isDartCoreDouble || type.isDartCoreNum || type.isDartCoreBool || _isEnum(type);

  static bool _isEnum(DartType type) => type is InterfaceType && type.element is EnumElement;
}
