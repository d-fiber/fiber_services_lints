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

import 'package:fiber_services_lints/src/fixes/flow/remove_async.dart';
import 'package:fiber_services_lints/src/rules/flow/service_async_needs_await.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ServiceAsyncNeedsAwaitTest);
  });
}

@reflectiveTest
final class ServiceAsyncNeedsAwaitTest extends ServicesRuleTest {
  static const String _file = 'src/session/session_service.dart';

  @override
  void setUp() {
    rule = ServiceAsyncNeedsAwait();
    super.setUp();
  }

  static String _fileOf(String members) =>
      '${ServicesRuleTest.import}'
      'abstract interface class SessionService {}\n'
      '\n'
      '@Service()\n'
      'final class SessionServiceImpl extends ServiceImpl implements SessionService {\n'
      "  final PreferenceStringOrNull _token = PreferenceStringOrNull(key: 'token');\n"
      '\n'
      '$members'
      '}\n';

  Future<void> test_asyncWithoutAwait() async {
    // Arrange
    final code = _fileOf('  Future<bool> clearToken() async => _token.set(null);\n');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^clearToken^']);
  }

  Future<void> test_correctionGivesTheSynchronousForm() async {
    // Arrange
    final code = _fileOf('  Future<int> count(int from) async {\n    return from;\n  }\n');

    // Act
    final unit = await resolve(file: _file, code: code);

    // Assert
    expect(
      unit.diagnostics.map((diagnostic) => diagnostic.correctionMessage),
      contains(contains("'int count(int from)'")),
    );
  }

  Future<void> test_awaits() async {
    // Arrange
    final code = _fileOf('  Future<bool> clearToken() async => await _token.set(null);\n');

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_awaitInAHandlerDoesNotCount() async {
    // Arrange
    final code = _fileOf(
      '  Future<void> watch() async {\n'
      '    _token.stream.listen((token) async => await _token.set(token));\n'
      '  }\n',
    );

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^watch^']);
  }

  Future<void> test_hooksAreLeftAlone() async {
    // Arrange
    final code = _fileOf(
      '  @override\n'
      '  Future<void> init() async {\n'
      '    print(1);\n'
      '  }\n'
      '\n'
      '  @override\n'
      '  Future<void> dispose() async {}\n',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_generatorIsLeftAlone() async {
    // Arrange
    final code = _fileOf('  Stream<int> count() async* {\n    yield 1;\n  }\n');

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_fixRemovesAsyncFromAnArrow() async {
    // Arrange
    final code = _fileOf('  Future<bool> clearToken() async => _token.set(null);\n');
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(RemoveAsync.new);

    // Assert
    expect(fixed, contains('  Future<bool> clearToken() => _token.set(null);\n'));
  }

  Future<void> test_fixRemovesAsyncFromASingleReturn() async {
    // Arrange
    final code = _fileOf('  Future<bool> clearToken() async {\n    return _token.set(null);\n  }\n');
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(RemoveAsync.new);

    // Assert
    expect(fixed, contains('  Future<bool> clearToken() {\n'));
  }

  Future<void> test_fixLeavesABodyThatDoesMore() async {
    // Arrange
    final code = _fileOf('  Future<void> stop() async {\n    print(1);\n  }\n');
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(RemoveAsync.new);

    // Assert
    expect(fixed, code);
  }
}
