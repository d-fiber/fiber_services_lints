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
import 'package:fiber_services_lints/src/analysis/services/handler_size.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_extension.dart';
import 'package:fiber_services_lints/src/analysis/services/service_listen.dart';

/// The handler of a subscription written in the wrong place, as
/// `service_stream_listener_handler` reads it: a complex function written
/// in the `listen`, or a simple method of the extension given by name to
/// that one `listen` only.
final class MisplacedHandler {
  /// The subscription.
  final ServiceListen listen;

  /// The handler, a function or the name of a method.
  final Expression handler;

  /// The method of the extension given by name, or null for a function.
  final MethodDeclaration? method;

  /// How much the handler does.
  final HandlerSize size;

  const MisplacedHandler._({required this.listen, required this.handler, required this.method, required this.size});

  /// The misplaced handlers of [service], declared in [unit].
  static List<MisplacedHandler> of({required ServiceDeclaration service, required CompilationUnit unit}) {
    final extension = ServiceExtension(service: service, unit: unit, content: '');
    final methods = extension.methods;
    final misplaced = <MisplacedHandler>[];
    for (final listen in ServiceListen.of(service: service, unit: unit)) {
      final handler = listen.handler;
      if (handler is FunctionExpression) {
        final size = HandlerSize.of(handler.body);
        if (!size.isSimple) {
          misplaced.add(MisplacedHandler._(listen: listen, handler: handler, method: null, size: size));
        }
        continue;
      }
      final element = switch (handler) {
        SimpleIdentifier(:final element) => element,
        PropertyAccess(target: ThisExpression(), :final propertyName) => propertyName.element,
        _ => null,
      };
      if (element is! MethodElement || !extension.isMember(element)) continue;
      final method = methods.where((entry) => entry.declaredFragment?.element == element).firstOrNull;
      if (method == null || method.isGetter || method.isSetter || _usesOf(unit: unit, element: element) != 1) continue;
      final size = HandlerSize.of(method.body);
      if (size.isSimple) {
        misplaced.add(MisplacedHandler._(listen: listen, handler: handler!, method: method, size: size));
      }
    }
    return misplaced;
  }

  static int _usesOf({required CompilationUnit unit, required Element element}) {
    final counter = _Uses(element);
    unit.accept(counter);
    return counter.count;
  }
}

/// Counts the uses of a method in a file.
final class _Uses extends RecursiveAstVisitor<void> {
  final Element target;
  int count = 0;

  _Uses(this.target);

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (!node.inDeclarationContext() && node.element == target) {
      count++;
    }
  }
}
