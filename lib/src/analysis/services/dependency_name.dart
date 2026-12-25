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
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/text/letter_case.dart';

/// The name of the field that keeps a service another service receives:
/// `_` followed by the getter `Services` reads that service with.
///
/// The getter is the `name` of its `@Service(name: ...)`, else the name of
/// its contract without `Service`, in lowerCamelCase, as the builder writes
/// it. Every file then calls a service by the same name:
///
/// ```dart
/// DependencyName.of(taskServiceType); // '_task'
/// DependencyName.of(blockedContactServiceType); // '_blockedContact'
/// DependencyName.of(featureFlagServiceType); // '_flags', with @Service(name: 'flags')
/// ```
abstract final class DependencyName {
  /// The name of a field of [type], or null when [type] is not a service
  /// nor the contract of a service of its library.
  static String? of(DartType? type) {
    if (type is! InterfaceType) return null;
    final element = type.element;
    final InterfaceElement contract;
    final List<ClassElement> services;
    if (element is ClassElement && ServiceDeclaration.isServiceElement(element)) {
      contract = ServiceDeclaration.contractOf(element) ?? element;
      services = <ClassElement>[element];
    } else {
      contract = element;
      services = ServiceDeclaration.implementationsOf(element);
    }
    if (services.isEmpty) return null;
    final name =
        ServiceDeclaration.nameOf(services.first) ?? LetterCase.camelCaseOf(_withoutSuffix(contract.name ?? ''));
    return name.isEmpty ? null : '_$name';
  }

  static String _withoutSuffix(String name) {
    const suffix = 'Service';
    return name.endsWith(suffix) && name != suffix ? name.substring(0, name.length - suffix.length) : name;
  }
}
