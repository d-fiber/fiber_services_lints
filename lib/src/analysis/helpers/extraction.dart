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
import 'package:fiber_services_lints/src/analysis/helpers/captured_code.dart';
import 'package:fiber_services_lints/src/analysis/helpers/extracted_name.dart';

/// Code of a member of a service moved into a new method of its extension:
/// the text of that method, and the call that replaces the code.
///
/// ```dart
/// _database = await ServicesTables.open();
///
/// // becomes the call
///
/// await openDatabase();
///
/// // to the method
///
/// Future<void> openDatabase() async => _database = await ServicesTables.open();
/// ```
///
/// The parameters and local variables the code reads become the parameters
/// of the method: one is positional, two or more are named. Nothing is
/// extracted when the code writes one of them, returns, breaks, continues,
/// uses `super`, a local function or a type parameter, or throws as its only
/// expression.
final class Extraction {
  /// The new method, indented for the extension.
  final String method;

  /// The call to the new method, such as `await openDatabase()`.
  final String call;

  /// Whether the call passes parameters or local variables, which exist
  /// only where the code was.
  final bool hasArguments;

  const Extraction._({required this.method, required this.call, this.hasArguments = false});

  /// Whether the call awaits the new method.
  bool get isAwaited => call.startsWith('await ');

  /// [expression] as a method [name] that returns its value.
  static Extraction? ofValue({required Expression expression, required String name, required String content}) {
    final captures = CapturedCode.of(<AstNode>[expression]);
    if (captures == null) return null;
    final signature = captures.signature(name);
    if (expression is AwaitExpression) {
      final future = expression.expression;
      final type = _typeOf(future.staticType);
      if (type == null || captures.isAsync(except: expression)) return null;
      final source = captures.textOf(start: future.offset, end: future.end, content: content);
      return Extraction._(
        method: _isNullableFuture(future.staticType)
            ? '  Future<void> $signature => $source ?? Future<void>.value();'
            : '  ${_futureTextOf(future.staticType) ?? type} $signature => $source;',
        call: 'await ${captures.call(name)}',
        hasArguments: captures.variables.isNotEmpty,
      );
    }
    final type = _typeOf(expression.staticType);
    if (type == null) return null;
    if (_isNullableFuture(expression.staticType) && !captures.isAsync()) {
      final source = captures.textOf(start: expression.offset, end: expression.end, content: content);
      return Extraction._(
        method: '  Future<void> $signature => $source ?? Future<void>.value();',
        call: captures.call(name),
        hasArguments: captures.variables.isNotEmpty,
      );
    }
    if (captures.isAsync()) {
      return Extraction._(
        method:
            '  Future<$type> $signature async => ${captures.textOf(start: expression.offset, end: expression.end, content: content)};',
        call: 'await ${captures.call(name)}',
        hasArguments: captures.variables.isNotEmpty,
      );
    }
    return Extraction._(
      method:
          '  $type $signature => ${captures.textOf(start: expression.offset, end: expression.end, content: content)};',
      call: captures.call(name),
      hasArguments: captures.variables.isNotEmpty,
    );
  }

  /// [statement] as a method [name]; its call is a statement too.
  static Extraction? ofStatement({
    required ExpressionStatement statement,
    required String name,
    required String content,
  }) {
    final effect = ofEffect(expression: statement.expression, name: name, content: content);
    return effect == null
        ? null
        : Extraction._(method: effect.method, call: '${effect.call};', hasArguments: effect.hasArguments);
  }

  /// [expression], run for what it does rather than for its value, as a
  /// method [name], such as the body of `init() async => _xSub = ...listen(...)`.
  static Extraction? ofEffect({required Expression expression, required String name, required String content}) {
    if (expression is ThrowExpression) return null;
    if (expression is AwaitExpression) return ofValue(expression: expression, name: name, content: content);
    final captures = CapturedCode.of(<AstNode>[expression]);
    if (captures == null) return null;
    final signature = captures.signature(name);
    final source = captures.textOf(start: expression.offset, end: expression.end, content: content);
    if (captures.isAsync()) {
      return Extraction._(
        method: '  Future<void> $signature async => $source;',
        call: 'await ${captures.call(name)}',
        hasArguments: captures.variables.isNotEmpty,
      );
    }
    final type = expression.staticType;
    final isFuture =
        type != null && (type.isDartAsyncFuture || type.isDartAsyncFutureOr) && expression is! AssignmentExpression;
    final returned = isFuture ? _futureTextOf(type) ?? _typeOf(type) : 'void';
    if (returned == null) return null;
    if (isFuture && _isNullableFuture(type)) {
      return Extraction._(
        method: '  Future<void> $signature => $source ?? Future<void>.value();',
        call: captures.call(name),
        hasArguments: captures.variables.isNotEmpty,
      );
    }
    return Extraction._(
      method: '  $returned $signature => $source;',
      call: captures.call(name),
      hasArguments: captures.variables.isNotEmpty,
    );
  }

  /// [statements], written one after another, as a method [name] whose call
  /// is a statement; one statement is written with `=>`.
  static Extraction? ofStatements({
    required List<Statement> statements,
    required String name,
    required String content,
  }) {
    if (statements.length == 1 && statements.single is ExpressionStatement) {
      return ofStatement(statement: statements.single as ExpressionStatement, name: name, content: content);
    }
    final captures = CapturedCode.of(statements);
    if (captures == null || statements.isEmpty) return null;
    final signature = captures.signature(name);
    final body = captures.textOf(
      start: _lineStartOf(content: content, offset: statements.first.offset),
      end: statements.last.end,
      content: content,
    );
    final isAsync = captures.isAsync();
    return Extraction._(
      method: '  ${isAsync ? 'Future<void>' : 'void'} $signature ${isAsync ? 'async ' : ''}{\n$body\n  }',
      call: '${isAsync ? 'await ' : ''}${captures.call(name)};',
      hasArguments: captures.variables.isNotEmpty,
    );
  }

  /// The name of a method that does [node]: `listenTo` and the stream when
  /// it subscribes to one, `log` and the message when it logs, `enqueue`
  /// and the job when it adds one through `jobs`, the verb of
  /// the call and what it acts on otherwise, as `openDatabase` for
  /// `_database = await ServicesTables.open()` and `closeTasks` for
  /// `_tasks.close()`.
  static String nameOf(AstNode node) => ExtractedName.of(node);

  static String? _typeOf(DartType? type) {
    if (type == null || type is InvalidType || type is DynamicType) return null;
    return type.getDisplayString();
  }

  /// `Future<void>` for a future whose value nothing reads, such as the
  /// `Future<dynamic>` of `StreamController.close()`, or null for another
  /// type.
  static String? _futureTextOf(DartType? type) {
    if (type is! InterfaceType || !type.isDartAsyncFuture || type.typeArguments.length != 1) return null;
    final value = type.typeArguments.single;
    return value is DynamicType || value is VoidType ? 'Future<void>' : null;
  }

  /// Whether [type] is a future that may be null, such as the
  /// `Future<void>?` of `_xSub?.cancel()`: the method is then `async`, and
  /// returns a `Future<void>`.
  static bool _isNullableFuture(DartType? type) =>
      type is InterfaceType && type.isDartAsyncFuture && type.nullabilitySuffix == NullabilitySuffix.question;

  static int _lineStartOf({required String content, required int offset}) => content.lastIndexOf('\n', offset - 1) + 1;
}
