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

/// The groups of analytics events of a file, the classes annotated with
/// `@Analytics`, and their events, the methods annotated with `@Track`.
///
/// A service sends its events, so its group sits in its file, right below
/// its group of log messages and above its contract:
///
/// ```dart
/// part '../../gen/analytika/payments/payment_service.g.dart';
///
/// @Analytics(tag: 'payment')
/// abstract final class PaymentAnalytics {
///   @Track()
///   void succeeded({required int amountCents});
/// }
///
/// abstract interface class PaymentService { ... }
/// ```
abstract final class AnalyticsGroups {
  /// The name of the annotation of a group, exported by `fiber_services`.
  static const String annotation = 'Analytics';

  /// The name of the annotation of an event of a group.
  static const String track = 'Track';

  /// The classes of [unit] annotated with `@Analytics`, in the order of the
  /// file.
  static List<ClassDeclaration> of(CompilationUnit unit) => <ClassDeclaration>[
    for (final member in unit.declarations)
      if (member is ClassDeclaration && member.metadata.any(isGroup)) member,
  ];

  /// Whether [meta] is `@Analytics`, also when written through an import
  /// prefix.
  static bool isGroup(Annotation meta) => _nameOf(meta) == annotation;

  /// Whether [meta] is `@Track`, also when written through an import
  /// prefix.
  static bool isTrack(Annotation meta) => _nameOf(meta) == track;

  /// The events of [group], its methods annotated with `@Track`, in the
  /// order of the class.
  static List<MethodDeclaration> tracksOf(ClassDeclaration group) => <MethodDeclaration>[
    for (final member in group.body.members)
      if (member is MethodDeclaration && member.metadata.any(isTrack)) member,
  ];

  /// The literal of the argument [label] of the `@Analytics` of [group],
  /// such as `'payment'` of `@Analytics(tag: 'payment')`, or null when it
  /// is not written as a plain string.
  static SimpleStringLiteral? literalOf({required ClassDeclaration group, required String label}) {
    for (final meta in group.metadata) {
      if (!isGroup(meta)) continue;
      for (final argument in meta.arguments?.arguments ?? const <Argument>[]) {
        if (argument is NamedArgument && argument.name.lexeme == label) {
          final value = argument.argumentExpression;
          return value is SimpleStringLiteral ? value : null;
        }
      }
    }
    return null;
  }

  static String _nameOf(Annotation meta) {
    final element = meta.element;
    if (element is ConstructorElement) return element.enclosingElement.name ?? '';
    return switch (meta.name) {
      PrefixedIdentifier(:final identifier) => identifier.name,
      final Identifier identifier => identifier.name,
    };
  }
}
