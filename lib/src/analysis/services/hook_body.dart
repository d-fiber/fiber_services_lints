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
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';

/// A hook of an implementation, such as `init` or `dispose`, read with the
/// helpers it calls: the methods of the unnamed extension below the class
/// that its body calls by name, and those they call in turn.
///
/// The rules that ask a hook to do something, set a `late` field in
/// `init()` or release a resource in `dispose()`, read these bodies, so the
/// work can move to a helper with a name:
///
/// ```dart
/// @override
/// Future<void> init() async {
///   await openDatabase(); // read too
///   reload(); // read too
/// }
///
/// extension on TaskServiceImpl {
///   Future<void> openDatabase() async => _database = await ServicesTables.open();
///
///   void reload() => showTasks(); // read too
///
///   void showTasks() { ... }
/// }
/// ```
final class HookBody {
  /// The declaration of the hook, or null when the class does not override
  /// it.
  final MethodDeclaration? hook;

  /// The bodies read: the one of [hook], then those of the helpers it calls.
  final List<FunctionBody> bodies;

  const HookBody._({required this.hook, required this.bodies});

  /// The hook [name] of [service], declared in [unit].
  static HookBody of({required ServiceDeclaration service, required CompilationUnit unit, required String name}) {
    final body = service.node.body;
    final hook = body is BlockClassBody
        ? body.members.whereType<MethodDeclaration>().where((member) => member.name.lexeme == name).firstOrNull
        : null;
    if (hook == null) return const HookBody._(hook: null, bodies: <FunctionBody>[]);
    final helpers = _helpersOf(service: service, unit: unit);
    final bodies = <FunctionBody>[hook.body];
    final read = <MethodDeclaration>{};
    for (var index = 0; index < bodies.length; index++) {
      final called = _CalledNames();
      bodies[index].accept(called);
      for (final helper in helpers) {
        if (called.names.contains(helper.name.lexeme) && read.add(helper)) {
          bodies.add(helper.body);
        }
      }
    }
    return HookBody._(hook: hook, bodies: bodies);
  }

  /// Whether one of [bodies] holds a node that [matches].
  bool contains(bool Function(AstNode node) matches) {
    final finder = _Finder(matches);
    for (final body in bodies) {
      body.accept(finder);
      if (finder.isFound) return true;
    }
    return false;
  }

  static List<MethodDeclaration> _helpersOf({required ServiceDeclaration service, required CompilationUnit unit}) {
    final helpers = <MethodDeclaration>[];
    for (final declaration in unit.declarations) {
      if (declaration is! ExtensionDeclaration || declaration.name != null) continue;
      if (declaration.onClause?.extendedType.type?.element != service.element) continue;
      final body = declaration.body;
      if (body is BlockClassBody) {
        helpers.addAll(body.members.whereType<MethodDeclaration>());
      }
    }
    return helpers;
  }
}

/// The names of the methods called without a target, or on `this`.
final class _CalledNames extends RecursiveAstVisitor<void> {
  final List<String> names = <String>[];

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final target = node.target;
    if (target == null || target is ThisExpression) {
      names.add(node.methodName.name);
    }
    super.visitMethodInvocation(node);
  }
}

/// Finds a node that [matches].
final class _Finder extends GeneralizingAstVisitor<void> {
  final bool Function(AstNode node) matches;
  bool isFound = false;

  _Finder(this.matches);

  @override
  void visitNode(AstNode node) {
    if (isFound) return;
    if (matches(node)) {
      isFound = true;
      return;
    }
    super.visitNode(node);
  }
}
