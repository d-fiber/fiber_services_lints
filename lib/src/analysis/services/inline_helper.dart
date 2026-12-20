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
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_extension.dart';
import 'package:fiber_services_lints/src/analysis/services/trivial_call.dart';

/// A helper of the extension of a service that is better written where it
/// is called: what `service_helper_inline` reports and its fix writes in
/// place.
///
/// Its body is one [TrivialCall] on its parameters, and the file calls it
/// once, as a statement, with values already at hand:
///
/// ```dart
/// void discard(DraftId id) {
///   ...
///   removeAt(index); // _drafts.removeAt(index);
/// }
///
/// extension on DraftServiceImpl {
///   void removeAt(int index) => _drafts.removeAt(index);
/// }
/// ```
final class InlineHelper {
  /// The helper.
  final MethodDeclaration helper;

  /// Its body.
  final TrivialCall body;

  /// The only call of the helper.
  final MethodInvocation call;

  /// The source of each parameter of the helper at [call].
  final Map<Element, String> arguments;

  const InlineHelper._({required this.helper, required this.body, required this.call, required this.arguments});

  /// What [call] becomes once [helper] is written in its place.
  String get replacement => body.sourceWith(arguments);

  /// The helpers of the extension of [service] in [unit] to write in place.
  static List<InlineHelper> of({required ServiceDeclaration service, required CompilationUnit unit}) {
    if (!service.isAnnotated || !service.isExtendingServiceImpl) return const <InlineHelper>[];
    final extension = ServiceExtension(service: service, unit: unit, content: '');
    final methods = extension.methods;
    if (methods.isEmpty) return const <InlineHelper>[];
    final calls = _Calls({
      for (final method in methods)
        if (method.declaredFragment?.element case final element?) element,
    });
    unit.accept(calls);
    return <InlineHelper>[
      for (final method in methods)
        if (_inline(method: method, service: service, calls: calls) case final helper?) helper,
    ];
  }

  /// [method] as an [InlineHelper], `null` when it does more, is called
  /// more than once, or not as a statement.
  static InlineHelper? _inline({
    required MethodDeclaration method,
    required ServiceDeclaration service,
    required _Calls calls,
  }) {
    final element = method.declaredFragment?.element;
    final parameters = method.parameters;
    if (element == null || parameters == null || method.isGetter || method.isSetter || method.isOperator) return null;
    if (method.isStatic || method.typeParameters != null) return null;
    final expression = _expressionOf(method.body);
    if (expression == null) return null;
    final own = <Element>{
      for (final parameter in parameters.parameters)
        if (parameter.declaredFragment?.element case final element?) element,
    };
    final body = TrivialCall.of(expression: expression, service: service, isValue: own.contains);
    if (body == null) return null;
    final uses = calls.uses[element] ?? const <SimpleIdentifier>[];
    if (uses.length != 1) return null;
    final call = uses.single.parent;
    if (call is! MethodInvocation || call.methodName != uses.single) return null;
    if (call.target != null && call.target is! ThisExpression) return null;
    if (method.body.isAsynchronous && !body.isAwaited) return null;
    final statement = call.parent is AwaitExpression ? call.parent?.parent : call.parent;
    if (statement is! ExpressionStatement) return null;
    if (body.isAwaited && call.parent is! AwaitExpression) return null;
    final arguments = <Element, String>{};
    for (final argument in call.argumentList.arguments) {
      final parameter = argument.correspondingParameter;
      final value = argument.argumentExpression;
      if (parameter == null || !TrivialCall.isPlainValue(expression: value, isValue: TrivialCall.isLocal)) return null;
      arguments[parameter] = value.toSource();
    }
    if (!own.every(arguments.containsKey)) return null;
    return InlineHelper._(helper: method, body: body, call: call, arguments: arguments);
  }

  static Expression? _expressionOf(FunctionBody body) => switch (body) {
    ExpressionFunctionBody(:final expression) => expression,
    BlockFunctionBody(:final block) when block.statements.length == 1 => switch (block.statements.single) {
      ExpressionStatement(:final expression) => expression,
      _ => null,
    },
    _ => null,
  };
}

/// The uses of the helpers of an extension in a file.
final class _Calls extends RecursiveAstVisitor<void> {
  final Set<Element> helpers;
  final Map<Element, List<SimpleIdentifier>> uses = <Element, List<SimpleIdentifier>>{};

  _Calls(this.helpers);

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    final element = node.element;
    if (element != null && helpers.contains(element) && !node.inDeclarationContext()) {
      (uses[element] ??= <SimpleIdentifier>[]).add(node);
    }
  }
}
