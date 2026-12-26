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
import 'package:analyzer/dart/element/element.dart';
import 'package:fiber_services_lints/src/analysis/services/service_extension.dart';

/// A helper of the extension of a service written below one that comes
/// after it, with the first such helper.
final class MisplacedHelper {
  /// The helper written too low.
  final MethodDeclaration member;

  /// The first helper above [member] that comes after it.
  final MethodDeclaration above;

  /// Whether the class, or a helper it calls, calls [above]: when it does
  /// not, [above] goes to the end.
  final bool isAboveCalled;

  /// The [member] written below [above].
  const MisplacedHelper({required this.member, required this.above, required this.isAboveCalled});
}

/// The order of the helpers in the extension right below a service: the
/// order in which the class first calls them, its members read from the
/// top, depth first, so a helper is followed by the helpers it calls; the
/// helpers the class never calls come last, in the order they are written.
///
/// ```dart
/// final class SyncServiceImpl extends ServiceImpl implements SyncService {
///   @override
///   Future<void> sync() => uploadTasks();
///
///   @override
///   Future<void> initialize() async => listenToNetwork();
/// }
///
/// extension on SyncServiceImpl {
///   Future<void> uploadTasks() async { ... } // called first, by sync
///
///   void listenToNetwork() => daemon.network.stream.listen(onNetwork); // then by initialize
///
///   void onNetwork(DeviceNetwork network) { ... } // called by listenToNetwork
/// }
/// ```
final class ExtensionOrder {
  /// The helpers of the extension, in the order of the file.
  final List<MethodDeclaration> written;

  /// The helpers of the extension, in their order.
  final List<MethodDeclaration> ordered;

  /// The helpers the class calls, itself or through another helper.
  final Set<MethodDeclaration> called;

  const ExtensionOrder._({required this.written, required this.ordered, required this.called});

  /// The order of the helpers of the extension below the service of
  /// [extension], or null when there is none.
  static ExtensionOrder? of(ServiceExtension extension) {
    final body = extension.below?.body;
    if (body is! BlockClassBody) return null;
    final written = body.members.whereType<MethodDeclaration>().toList();
    final walk = _Walk(written);
    final classBody = extension.service.node.body;
    if (classBody is BlockClassBody) {
      for (final member in classBody.members) {
        member.accept(walk);
      }
    }
    final called = Set<MethodDeclaration>.of(walk.ordered);
    for (final helper in written) {
      walk.reach(helper);
    }
    return ExtensionOrder._(written: written, ordered: walk.ordered, called: called);
  }

  /// The helpers written below one that comes after them.
  List<MisplacedHelper> get misplaced {
    final misplaced = <MisplacedHelper>[];
    final seen = <MethodDeclaration>[];
    for (final helper in written) {
      final rank = ordered.indexOf(helper);
      final above = seen.where((other) => ordered.indexOf(other) > rank).firstOrNull;
      if (above != null) {
        misplaced.add(MisplacedHelper(member: helper, above: above, isAboveCalled: called.contains(above)));
      }
      seen.add(helper);
    }
    return misplaced;
  }
}

/// Walks the code of a service, adding each helper it reaches to [ordered],
/// then walking that helper before going on.
final class _Walk extends RecursiveAstVisitor<void> {
  final List<MethodDeclaration> helpers;
  final List<MethodDeclaration> ordered = <MethodDeclaration>[];

  _Walk(this.helpers);

  /// Adds [helper], then the helpers it calls, unless it was reached
  /// already.
  void reach(MethodDeclaration helper) {
    if (ordered.contains(helper)) return;
    ordered.add(helper);
    helper.body.accept(this);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    final helper = _helperOf(node.element);
    if (helper != null) reach(helper);
    super.visitSimpleIdentifier(node);
  }

  MethodDeclaration? _helperOf(Element? element) {
    final base = element?.baseElement;
    if (base == null) return null;
    return helpers.where((helper) => helper.declaredFragment?.element == base).firstOrNull;
  }
}
