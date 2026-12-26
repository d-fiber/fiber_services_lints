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

import 'package:fiber_services_lints/src/fixes/lifecycle/write_hook_signature.dart';
import 'package:fiber_services_lints/src/rules/lifecycle/service_hook_signature.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() => defineReflectiveSuite(() => defineReflectiveTests(ServiceHookSignatureTest));

@reflectiveTest
final class ServiceHookSignatureTest extends ServicesRuleTest {
  static const String _file = 'src/sync/sync_service.dart';

  @override
  void setUp() {
    rule = ServiceHookSignature();
    super.setUp();
  }

  /// The file whose `SyncServiceImpl` overrides `initialize` as [initialize], with the
  /// helpers `listen`, which returns nothing, and `load`, which returns a
  /// `Future`.
  static String _fileOf(String initialize) =>
      "import 'dart:async';\n\n"
      '${ServicesRuleTest.import}'
      'abstract interface class SyncService {}\n\n'
      '@Service()\n'
      'final class SyncServiceImpl extends ServiceImpl implements SyncService {\n'
      '  @override\n'
      '  $initialize\n'
      '}\n\n'
      'extension on SyncServiceImpl {\n'
      '  void listen() {}\n\n'
      '  Future<void> load() async => listen();\n'
      '}\n';

  Future<void> test_asyncArrowThatAwaitsNothing() async {
    // Assert
    await assertInFile(file: _file, code: _fileOf('Future<void> initialize() async => listen();'));
  }

  Future<void> test_futureArrow() async {
    // Assert
    await assertInFile(file: _file, code: _fileOf('Future<void> initialize() => load();'));
  }

  Future<void> test_asyncBlockOfSeveralSteps() async {
    // Assert
    await assertInFile(
      file: _file,
      code: _fileOf('Future<void> initialize() async {\n    await load();\n    await load();\n  }'),
    );
  }

  Future<void> test_asyncBlockThatAwaitsNothing() async {
    // Assert
    await assertInFile(
      file: _file,
      code: _fileOf('Future<void> initialize() async {\n    listen();\n    listen();\n  }'),
    );
  }

  Future<void> test_futureOr() async {
    // Arrange
    final code = _fileOf('FutureOr<void> initialize() => listen();');

    // Act
    final unit = await resolve(file: _file, code: code);

    // Assert
    expect(
      unit.diagnostics
          .where((diagnostic) => diagnostic.diagnosticCode.type.name == 'LINT')
          .map((diagnostic) => diagnostic.message),
      <String>[
        "'FutureOr<void> initialize()' is written 'Future<void> initialize() async => listen();' when it awaits nothing.",
      ],
    );
  }

  Future<void> test_voidArrow() async {
    // Arrange
    final code = _fileOf('void initialize() => listen();');

    // Act
    final unit = await resolve(file: _file, code: code);

    // Assert
    expect(
      unit.diagnostics
          .where((diagnostic) => diagnostic.diagnosticCode.type.name == 'LINT')
          .map((diagnostic) => diagnostic.message),
      <String>["'void initialize()' is written 'Future<void> initialize() async => listen();' when it awaits nothing."],
    );
  }

  Future<void> test_asyncArrowThatReturnsAFuture() async {
    // Assert
    await assertInFile(
      file: _file,
      code: _fileOf('Future<void> initialize() async => load();'),
      at: <String>['^initialize^()'],
    );
  }

  Future<void> test_asyncArrow() async {
    // Arrange
    final code = _fileOf('Future<void> initialize() async => await load();');

    // Act
    final unit = await resolve(file: _file, code: code);

    // Assert
    expect(
      unit.diagnostics
          .where((diagnostic) => diagnostic.diagnosticCode.type.name == 'LINT')
          .map((diagnostic) => diagnostic.message),
      <String>[
        "'Future<void> initialize() async' is written 'Future<void> initialize() => load();' when it returns the Future of one "
            'step.',
      ],
    );
  }

  Future<void> test_asyncBlockOfOneStep() async {
    // Assert
    await assertInFile(
      file: _file,
      code: _fileOf('Future<void> initialize() async {\n    await load();\n  }'),
      at: <String>['^initialize^()'],
    );
  }

  Future<void> test_initializeOfTheContractIsLeftAlone() async {
    // Arrange
    final code = _fileOf('Future<void> initialize() async => await load();')
        .replaceFirst('class SyncService {}', 'class SyncService {\n  Future<void> initialize();\n}');

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_blockThatReturnsAFuture() async {
    // Assert
    await assertInFile(
      file: _file,
      code: _fileOf('Future<void> initialize() {\n    listen();\n    return load();\n  }'),
    );
  }

  Future<void> test_asyncBlockWithAnAsyncClosure() async {
    // Assert
    await assertInFile(
      file: _file,
      code: _fileOf(
        'Future<void> initialize() async {\n    listen();\n    unawaited(Future<void>(() async => await load()));\n  }',
      ),
    );
  }

  Future<void> test_awaitForIsAStep() async {
    // Assert
    await assertInFile(
      file: _file,
      code: _fileOf(
        'Future<void> initialize() async {\n    listen();\n    await for (final _ in Stream<int>.fromIterable(<int>[])) {}\n  }',
      ),
    );
  }

  Future<void> test_initializeOfAnotherSignatureIsLeftAlone() async {
    // Assert
    await assertInFile(file: _file, code: _fileOf('void listenTwice() {}').replaceFirst('  @override\n', ''));
  }

  Future<void> test_fixWritesTheArrowOfOneStep() async {
    // Arrange
    final unit = await resolve(file: _file, code: _fileOf('Future<void> initialize() async {\n    await load();\n  }'));

    // Act
    final fixed = await FixRunner(unit).fix(WriteHookSignature.new);

    // Assert
    expect(fixed, _fileOf('Future<void> initialize() => load();'));
  }

  Future<void> test_fixWritesAnAsyncBlock() async {
    // Arrange
    final unit = await resolve(file: _file, code: _fileOf('FutureOr<void> initialize() {\n    listen();\n  }'));

    // Act
    final fixed = await FixRunner(unit).fix(WriteHookSignature.new);

    // Assert
    expect(fixed, _fileOf('Future<void> initialize() async {\n    listen();\n  }'));
  }

  Future<void> test_fixWritesAsyncForSeveralSteps() async {
    // Arrange
    final unit = await resolve(
      file: _file,
      code: _fileOf('FutureOr<void> initialize() async {\n    await load();\n    listen();\n  }'),
    );

    // Act
    final fixed = await FixRunner(unit).fix(WriteHookSignature.new);

    // Assert
    expect(fixed, _fileOf('Future<void> initialize() async {\n    await load();\n    listen();\n  }'));
  }
}
