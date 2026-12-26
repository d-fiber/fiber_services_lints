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
import 'package:fiber_services_lints/src/analysis/helpers/extraction.dart';
import 'package:fiber_services_lints/src/rules/shape/service_overrides_call_extension.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/services_rule_test_base.dart';

void main() => defineReflectiveSuite(() => defineReflectiveTests(ExtractionTest));

@reflectiveTest
final class ExtractionTest extends ServicesRuleTest {
  static const String _file = 'src/tasks/task_service.dart';
  late String _content;

  @override
  void setUp() {
    rule = ServiceOverridesCallExtension();
    super.setUp();
  }

  /// The statements of `run` in a file whose class has [members] and whose
  /// `run` has [body].
  Future<List<Statement>> _statementsOf({required String body, String members = ''}) async {
    _content =
        '${ServicesRuleTest.import}'
        'final class Store {\n'
        '  Future<void> close() async {}\n'
        '  Future<int> count() async => 0;\n'
        '  int size() => 0;\n'
        '  Store orThrow() => this;\n'
        '  static Store open() => Store();\n'
        '  Future<dynamic> drop() async {}\n'
        '  List<Event> get events => <Event>[];\n'
        '  int indexOf(int value) => value;\n'
        '  void store() {}\n'
        '  static void enqueue({required Event task}) {}\n'
        '}\n'
        '\n'
        'final class TasksService {\n'
        '  Future<void> sync() async {}\n'
        '}\n'
        '\n'
        'final class SyncService {\n'
        '  Future<void> sync() async {}\n'
        '}\n'
        '\n'
        "String _archiveNameOf(int at) => '\$at';\n"
        '\n'
        'final class Event {}\n'
        '\n'
        'final class Tracker {\n'
        '  void track(Event event) {}\n'
        '}\n'
        '\n'
        'final class EventQueue {\n'
        '  void add(Event event) {}\n'
        '}\n'
        '\n'
        'final class Writer {\n'
        '  EventQueue get events => EventQueue();\n'
        '}\n'
        '\n'
        'class Base {\n'
        '  void reset() {}\n'
        '}\n'
        '\n'
        'final class Tasks extends Base {\n'
        '  final Store _store = Store();\n'
        '  Store? _spare;\n'
        '  final Tracker analytika = Tracker();\n'
        '  final Writer jobs = Writer();\n'
        '  int _total = 0;\n'
        '  final TasksService _sync = TasksService();\n'
        '  final SyncService _syncer = SyncService();\n'
        '  final ObservableBoolean _counted = ObservableBoolean();\n'
        '  static int _created = 0;\n'
        '  static int twice(int value) => value * 2;\n'
        '$members'
        '\n'
        '  Future<void> run(int count, String? title) async {\n'
        '$body'
        '  }\n'
        '}\n';
    final unit = await resolve(file: _file, code: _content);
    final finder = _RunFinder();
    unit.unit.accept(finder);
    return finder.statements;
  }

  Future<Extraction?> _ofStatement(String body) async {
    final statements = await _statementsOf(body: body);
    final statement = statements.single as ExpressionStatement;
    return Extraction.ofStatement(statement: statement, name: 'work', content: _content);
  }

  Future<void> test_nullableFutureIsAwaitedInAnAsyncMethod() async {
    // Act
    final extraction = await _ofStatement('    await _spare?.close();\n');

    // Assert
    expect(extraction?.method, '  Future<void> work() => _spare?.close() ?? Future<void>.value();');
    expect(extraction?.call, 'await work();');
  }

  Future<void> test_nullableFutureNotAwaited() async {
    // Act
    final extraction = await _ofStatement('    _spare?.close();\n');

    // Assert
    expect(extraction?.method, '  Future<void> work() => _spare?.close() ?? Future<void>.value();');
  }

  Future<void> test_nullableFutureReadAsAValue() async {
    // Arrange
    final statements = await _statementsOf(body: '    await _spare?.close();\n');
    final awaited = ((statements.single as ExpressionStatement).expression as AwaitExpression).expression;

    // Act
    final extraction = Extraction.ofValue(expression: awaited, name: 'work', content: _content);

    // Assert
    expect(extraction?.method, '  Future<void> work() => _spare?.close() ?? Future<void>.value();');
    expect(extraction?.call, 'work()');
  }

  Future<void> test_dynamicFutureReturnsAFutureOfVoid() async {
    // Act
    final extraction = await _ofStatement('    _store.drop();\n');

    // Assert
    expect(extraction?.method, '  Future<void> work() => _store.drop();');
  }

  Future<void> test_awaitedStatement() async {
    // Act
    final extraction = await _ofStatement('    await _store.close();\n');

    // Assert
    expect(extraction?.method, '  Future<void> work() => _store.close();');
    expect(extraction?.call, 'await work();');
    expect(extraction?.isAwaited, isTrue);
    expect(extraction?.isCapturing, isFalse);
  }

  Future<void> test_statementThatAwaitsInside() async {
    // Act
    final extraction = await _ofStatement('    print(await _store.count());\n');

    // Assert
    expect(extraction?.method, '  Future<void> work() async => print(await _store.count());');
    expect(extraction?.call, 'await work();');
  }

  Future<void> test_unawaitedFuture() async {
    // Act
    final extraction = await _ofStatement('    _store.close();\n');

    // Assert
    expect(extraction?.method, '  Future<void> work() => _store.close();');
    expect(extraction?.call, 'work();');
  }

  Future<void> test_throwStaysInPlace() async {
    // Act
    final extraction = await _ofStatement('    throw StateError(title ?? "");\n');

    // Assert
    expect(extraction, isNull);
  }

  Future<void> test_valueThatAwaitsInside() async {
    // Arrange
    final statements = await _statementsOf(body: '    print((await _store.count()) + count);\n');
    final call = (statements.single as ExpressionStatement).expression as MethodInvocation;
    final value = call.argumentList.arguments.single as Expression;

    // Act
    final extraction = Extraction.ofValue(expression: value, name: 'work', content: _content);

    // Assert
    expect(extraction?.method, '  Future<int> work(int count) async => (await _store.count()) + count;');
    expect(extraction?.call, 'await work(count)');
    expect(extraction?.isCapturing, isTrue);
  }

  Future<void> test_twoCapturesAreNamed() async {
    // Act
    final extraction = await _ofStatement('    print(count + (title?.length ?? 0));\n');

    // Assert
    expect(
      extraction?.method,
      '  void work({required int count, required String? title}) => '
      'print(count + (title?.length ?? 0));',
    );
    expect(extraction?.call, 'work(count: count, title: title);');
  }

  Future<void> test_promotedCaptureKeepsItsType() async {
    // Arrange
    final statements = await _statementsOf(body: '    if (title == null) return;\n    print(title.length);\n');

    // Act
    final extraction = Extraction.ofStatement(
      statement: statements.last as ExpressionStatement,
      name: 'work',
      content: _content,
    );

    // Assert
    expect(extraction?.method, '  void work(String title) => print(title.length);');
  }

  Future<void> test_functionInsideKeepsItsAwaits() async {
    // Act
    final extraction = await _ofStatement('    print(() async => await _store.count());\n');

    // Assert
    expect(extraction?.method, '  void work() => print(() async => await _store.count());');
  }

  Future<void> test_statements() async {
    // Arrange
    final statements = await _statementsOf(body: '    final size = _store.size();\n    print(size + count);\n');

    // Act
    final extraction = Extraction.ofStatements(statements: statements, name: 'work', content: _content);

    // Assert
    expect(
      extraction?.method,
      '  void work(int count) {\n    final size = _store.size();\n    print(size + count);\n  }',
    );
    expect(extraction?.call, 'work(count);');
  }

  Future<void> test_statementsThatAwait() async {
    // Arrange
    final statements = await _statementsOf(body: '    await _store.close();\n    print(count);\n');

    // Act
    final extraction = Extraction.ofStatements(statements: statements, name: 'work', content: _content);

    // Assert
    expect(extraction?.method, startsWith('  Future<void> work(int count) async {\n'));
    expect(extraction?.call, 'await work(count);');
  }

  Future<void> test_blockedCode() async {
    // Arrange
    final bodies = <String>[
      '    if (count > 0) return;\n',
      '    for (;;) {\n      if (count > 0) break;\n    }\n',
      '    super.reset();\n',
      '    count++;\n',
      '    ++count;\n',
      '    count += 1;\n',
    ];
    for (final body in bodies) {
      final statements = await _statementsOf(body: body);
      final inner = statements.single;
      final target = inner is ForStatement
          ? ((inner.body as Block).statements.single as IfStatement).thenStatement
          : inner;

      // Act
      final extraction = Extraction.ofStatements(statements: <Statement>[target], name: 'work', content: _content);

      // Assert
      expect(extraction, isNull, reason: body);
    }
  }

  Future<void> test_localFunctionFromOutside() async {
    // Arrange
    final statements = await _statementsOf(body: '    void say() {}\n    say();\n');

    // Act
    final extraction = Extraction.ofStatements(
      statements: <Statement>[statements.last],
      name: 'work',
      content: _content,
    );

    // Assert
    expect(extraction, isNull);
  }

  Future<void> test_names() async {
    // Arrange
    final names = <String, String>{
      '    analytika.track(Event());\n': 'trackEvent',
      '    jobs.events.add(Event());\n': 'enqueueEvent',
      '    print(Event());\n': 'print',
      '    _total = _store.orThrow().size();\n': 'setTotal',
      '    _total = count;\n': 'setTotal',
      '    final Event event = Event();\n': 'createEvent',
      '    final size = _store.size();\n': 'readSize',
      '    final total = _store.size();\n': 'sizeTotal',
      '    final copy = count;\n': 'readCopy',
      '    _store.close();\n': 'closeStore',
      '    Event();\n': 'createEvent',
      '    _total;\n': 'readTotal',
      '    1;\n': 'run',
      '    _total = Store.open().size();\n': 'sizeTotal',
      '    final index = _store.indexOf(count);\n': 'readIndex',
      '    final name = _archiveNameOf(count);\n': 'archiveNameOf',
      '    _store.events.length;\n': 'readEventsLength',
      '    _store.events[0].hashCode;\n': 'readHashCode',
      '    Future<void>.delayed(Duration.zero);\n': 'delayedFuture',
      '    _total++;\n': 'incrementTotal',
      '    _total--;\n': 'decrementTotal',
      '    _total += count;\n': 'increaseTotal',
      '    Store.open();\n': 'openStore',
      '    Store.enqueue(task: Event());\n': 'enqueueEvent',
      '    Store.open().size();\n': 'sizeOpen',
      '    DateTime.now().toUtc();\n': 'toUtcNow',
      '    Event().hashCode;\n': 'readHashCode',
      '    _counted.stream;\n': 'readCounted',
      '    _store.store();\n': 'runStore',
      '    _syncer.sync();\n': 'runSync',
      '    _sync.sync();\n': 'syncTasks',
    };
    for (final MapEntry(key: body, value: expected) in names.entries) {
      final statements = await _statementsOf(body: body);

      // Act
      final name = Extraction.nameOf(statements.single);

      // Assert
      expect(name, expected, reason: body);
    }
  }

  Future<void> test_nameOfAReturnAndAnExpression() async {
    // Arrange
    final statements = await _statementsOf(body: '    return _store.close();\n');
    final returned = statements.single as ReturnStatement;

    // Act
    final ofStatement = Extraction.nameOf(returned);
    final ofExpression = Extraction.nameOf(returned.expression!);

    // Assert
    expect(ofStatement, 'closeStore');
    expect(ofExpression, 'closeStore');
  }

  Future<void> test_staticMembersReadWithTheirClass() async {
    // Act
    final extraction = await _ofStatement('    _created++;\n');
    final call = await _ofStatement('    print(twice(Tasks._created));\n');

    // Assert
    expect(extraction?.method, '  void work() => Tasks._created++;');
    expect(call?.method, '  void work() => print(Tasks.twice(Tasks._created));');
  }

  Future<void> test_typeParameterOfTheMethod() async {
    // Arrange
    _content = '';
    final statements = await _statementsOf(body: '    void keep<T>(List<T> items) {\n      print(items);\n    }\n');
    final keep = (statements.single as FunctionDeclarationStatement).functionDeclaration;
    final print = (keep.functionExpression.body as BlockFunctionBody).block.statements.single;

    // Act
    final extraction = Extraction.ofStatements(statements: <Statement>[print], name: 'work', content: _content);

    // Assert
    expect(extraction, isNull);
  }
}

/// Finds the statements of the method `run`.
final class _RunFinder extends RecursiveAstVisitor<void> {
  List<Statement> statements = <Statement>[];

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    final body = node.body;
    if (node.name.lexeme == 'run' && body is BlockFunctionBody) {
      statements = body.block.statements;
    }
  }
}
