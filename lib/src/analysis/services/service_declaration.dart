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
import 'package:analyzer/dart/element/type.dart';
import 'package:fiber_services_lints/src/analysis/naming/text_name.dart';

/// A class of a file that the builder of `fiber_services` creates: one
/// annotated with `@Service()`, or one that extends or implements
/// `ServiceImpl`, with the contract it is read as.
///
/// The contract follows the rule of the builder: the abstract superclass of
/// the service, else its only interface, never `ServiceImpl`. A service with
/// neither, such as `AnalyticsService extends ServiceImpl`, is read as
/// itself and has no contract.
///
/// ```dart
/// abstract interface class ClockService {
///   DateTime now();
/// }
///
/// @Service(isInternal: true)
/// final class ClockServiceImpl extends ServiceImpl implements ClockService {
///   // contract: ClockService
/// }
/// ```
final class ServiceDeclaration {
  /// The package that declares `@Service` and `ServiceImpl` for the apps.
  static const String fiberServices = 'fiber_services';

  /// The package that declares them for the services of the web projects,
  /// such as fiber forge, which these rules read alike.
  static const String fiberWebServices = 'fiber_web_services';

  /// The packages whose `@Service`, `ServiceImpl`, `@Job` and
  /// `@Initialize` the rules read.
  static const List<String> servicePackages = <String>[fiberServices, fiberWebServices];

  /// The declaration of the service.
  final ClassDeclaration node;

  /// The class of the service.
  final ClassElement element;

  /// The type the service is read as, or null when it is read as itself.
  final InterfaceElement? contract;

  const ServiceDeclaration._({required this.node, required this.element, required this.contract});

  /// The services declared in [unit], in the order they are written.
  static List<ServiceDeclaration> inUnit(CompilationUnit unit) => <ServiceDeclaration>[
    for (final declaration in unit.declarations)
      if (declaration is ClassDeclaration) ?of(declaration),
  ];

  /// The service [node] declares, or null when it declares none.
  static ServiceDeclaration? of(ClassDeclaration node) {
    final element = node.declaredFragment?.element;
    if (element == null || !_isService(node: node, element: element)) return null;
    return ServiceDeclaration._(node: node, element: element, contract: contractOf(element));
  }

  /// The name of the service class, where a diagnostic about it goes.
  Token get name => node.namePart.typeName;

  /// Whether the service is written `extends ServiceImpl`, not
  /// `implements ServiceImpl` nor through another superclass.
  bool get isExtendingServiceImpl {
    final superclass = element.supertype;
    return superclass != null && _isServiceImpl(superclass);
  }

  /// The name the implementation of [contract] has: the name of the
  /// contract followed by `Impl`, as `ClockServiceImpl` for `ClockService`.
  static String implementationNameOf(String contract) => '${contract}Impl';

  /// Whether [element] comes from `fiber_services` or `fiber_web_services`.
  static bool isFromFiberServices(Element? element) {
    final uri = element?.library?.uri;
    return uri != null && uri.isScheme('package') && servicePackages.contains(uri.pathSegments.first);
  }

  /// Whether the service is annotated with `@Service()`, which the builder
  /// looks for.
  bool get isAnnotated => _isAnnotated(node);

  /// Whether [element] is a service, read from its element alone: it is
  /// annotated with `@Service()`, or a concrete class that extends or
  /// implements `ServiceImpl`.
  static bool isServiceElement(ClassElement element) =>
      _annotationOf(element) != null || (!element.isAbstract && element.allSupertypes.any(_isServiceImpl));

  /// Whether the service [element] is annotated with
  /// `@Service(isInternal: true)`, which keeps it out of `Services`.
  static bool isInternal(ClassElement element) =>
      _annotationOf(element)?.computeConstantValue()?.getField('isInternal')?.toBoolValue() ?? false;

  /// Whether [element] is created when it is first read, `isLazy: true`,
  /// rather than by `Services.initialize()`.
  static bool isLazy(ClassElement element) =>
      _annotationOf(element)?.computeConstantValue()?.getField('isLazy')?.toBoolValue() ?? false;

  /// The order `Services.initialize()` creates [element] in, `0` unless its
  /// `@Service` gives one: a smaller order is created first.
  static int orderOf(ClassElement element) =>
      _annotationOf(element)?.computeConstantValue()?.getField('order')?.toIntValue() ?? 0;

  /// The getter `@Service(name: ...)` gives [element] in `Services`, the
  /// name in lowerCamelCase (`shared_prefs` gives `sharedPrefs`), or null
  /// when its `@Service` gives none.
  static String? nameOf(ClassElement element) =>
      switch (_annotationOf(element)?.computeConstantValue()?.getField('name')?.toStringValue()) {
        final name? => TextName(name).member,
        null => null,
      };

  /// Whether [element] is the contract of a service declared in its
  /// library.
  static bool isContract(InterfaceElement element) =>
      element.library.classes.any((service) => isServiceElement(service) && contractOf(service) == element);

  /// The services of the library of [contract] read as [contract].
  static List<ClassElement> implementationsOf(InterfaceElement contract) => <ClassElement>[
    for (final service in contract.library.classes)
      if (isServiceElement(service) && contractOf(service) == contract) service,
  ];

  static ElementAnnotation? _annotationOf(ClassElement element) {
    for (final annotation in element.metadata.annotations) {
      final annotated = annotation.element;
      final type = annotated is ConstructorElement ? annotated.enclosingElement : annotated;
      if (type?.name == 'Service' && isFromFiberServices(type)) return annotation;
    }
    return null;
  }

  static bool _isService({required ClassDeclaration node, required ClassElement element}) =>
      _isAnnotated(node) || (!element.isAbstract && element.allSupertypes.any(_isServiceImpl));

  static bool _isAnnotated(ClassDeclaration node) {
    for (final annotation in node.metadata) {
      final annotated = annotation.element;
      final type = annotated is ConstructorElement ? annotated.enclosingElement : annotated;
      if (type?.name == 'Service' && isFromFiberServices(type)) return true;
    }
    return false;
  }

  /// The interfaces of the service other than `ServiceImpl`, such as
  /// `FlagService` and `Resettable`: with more than one, none is its
  /// contract, and the builder registers it as itself.
  List<String> get interfaceNames => <String>[
    for (final interface in element.interfaces)
      if (!_isServiceImpl(interface)) interface.getDisplayString(),
  ];

  /// The type the service [element] is read as, or null when it is read
  /// as itself.
  static InterfaceElement? contractOf(ClassElement element) {
    final superclass = element.supertype;
    final superElement = superclass?.element;
    if (superclass != null && superElement is ClassElement && superElement.isAbstract && !_isServiceImpl(superclass)) {
      return superElement;
    }
    final interfaces = <InterfaceType>[
      for (final interface in element.interfaces)
        if (!_isServiceImpl(interface)) interface,
    ];
    return interfaces.length == 1 ? interfaces.first.element : null;
  }

  static bool _isServiceImpl(InterfaceType type) =>
      type.element.name == 'ServiceImpl' && isFromFiberServices(type.element);
}
