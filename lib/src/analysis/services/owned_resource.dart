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
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:fiber_services_lints/src/analysis/services/hook_body.dart';
import 'package:fiber_services_lints/src/analysis/services/implementation_members.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';

/// A field of an implementation that holds something to release, which the
/// implementation created itself and its `dispose()` never releases.
///
/// Something to release is a value whose type has a `close()`, `cancel()`
/// or `dispose()` method that takes no argument: an `ObservableBoolean`,
/// a database opened in `init()`, a `StreamController`, a
/// `StreamSubscription`, a `Timer`. A field its constructor sets is a
/// dependency, released by the service that owns it, so it is left out.
///
/// ```dart
/// @Service()
/// final class SyncServiceImpl extends ServiceImpl implements SyncService {
///   final ObservableBoolean _isSyncing = ObservableBoolean(); // released below
///
///   @override
///   Future<void> dispose() => _isSyncing.close();
/// }
/// ```
final class OwnedResource {
  /// The methods that release a resource, in the order one is chosen when
  /// a type has several.
  static const List<String> releases = <String>['close', 'cancel', 'dispose'];

  /// The variable of the field.
  final VariableDeclaration variable;

  /// The type of the field, as a diagnostic names it.
  final String type;

  /// The method that releases it, such as `close`.
  final String release;

  /// Whether [release] returns a `Future`, which `dispose()` awaits.
  final bool isAsync;

  /// Whether the field may hold `null`, so `dispose()` releases it with `?.`.
  final bool isNullable;

  const OwnedResource._({
    required this.variable,
    required this.type,
    required this.release,
    required this.isAsync,
    required this.isNullable,
  });

  /// The resources of [service], declared in [unit], that its `dispose()`
  /// does not release, in the order of the class.
  static List<OwnedResource> unreleasedOf({required ServiceDeclaration service, required CompilationUnit unit}) {
    final members = ImplementationMembers.of(service: service, unit: unit);
    if (members == null) return const <OwnedResource>[];
    final dispose = HookBody.of(service: service, unit: unit, name: 'dispose');
    final unreleased = <OwnedResource>[];
    for (final member in members.members) {
      if (member is! FieldDeclaration || member.isStatic) continue;
      for (final variable in member.fields.variables) {
        final name = variable.name.lexeme;
        if (members.dependencies.contains(name)) continue;
        final resource = _of(variable);
        if (resource != null && !dispose.contains((node) => _isReleaseOf(node: node, name: name))) {
          unreleased.add(resource);
        }
      }
    }
    return unreleased;
  }

  /// The name of the field, such as `_isSyncing`.
  String get name => variable.name.lexeme;

  /// The call that releases it, such as `_isSyncing.close()` or
  /// `_networkSub?.cancel()`.
  String get call => '$name${isNullable ? '?.' : '.'}$release()';

  /// The statement that releases it in `dispose()`, such as
  /// `await _isSyncing.close();`, awaited when [isAwaitable].
  String statement({required bool isAwaitable}) =>
      '${isAsync && isAwaitable ? 'await ' : ''}$name${isNullable ? '?.' : '.'}$release();';

  /// Whether [type] holds something to release: it has a `close()`,
  /// `cancel()` or `dispose()` method that takes no argument.
  static bool isResource(DartType? type) {
    if (type is! InterfaceType) return false;
    return <InterfaceType>[type, ...type.allSupertypes].any(
      (candidate) => releases.any((release) {
        final method = candidate.getMethod(release);
        return method != null && !method.isStatic && method.formalParameters.every((parameter) => parameter.isOptional);
      }),
    );
  }

  static OwnedResource? _of(VariableDeclaration variable) {
    final type = variable.declaredFragment?.element.type;
    if (type is! InterfaceType) return null;
    for (final release in releases) {
      for (final candidate in <InterfaceType>[type, ...type.allSupertypes]) {
        final method = candidate.getMethod(release);
        if (method == null || method.isStatic || method.formalParameters.any((parameter) => !parameter.isOptional)) {
          continue;
        }
        final returned = method.returnType;
        return OwnedResource._(
          variable: variable,
          type: type.getDisplayString(),
          release: release,
          isAsync: returned.isDartAsyncFuture || returned.isDartAsyncFutureOr,
          isNullable: type.nullabilitySuffix == NullabilitySuffix.question,
        );
      }
    }
    return null;
  }

  static bool _isReleaseOf({required AstNode node, required String name}) {
    if (node is! MethodInvocation || !releases.contains(node.methodName.name)) return false;
    final target = node.realTarget;
    return switch (target) {
      SimpleIdentifier() => target.name == name,
      PropertyAccess(target: ThisExpression(), :final propertyName) => propertyName.name == name,
      _ => false,
    };
  }
}
