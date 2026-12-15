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

import 'package:fiber_services_lints/src/fixes/lifecycle/close_in_dispose.dart';
import 'package:fiber_services_lints/src/rules/lifecycle/service_closes_resources.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ServiceClosesResourcesTest);
  });
}

@reflectiveTest
final class ServiceClosesResourcesTest extends ServicesRuleTest {
  static const String _file = 'src/sync/sync_service.dart';

  @override
  void setUp() {
    rule = ServiceClosesResources();
    super.setUp();
  }

  /// A resource closed with a `Future`, and one cancelled at once, as a
  /// `StreamController` and a `Timer` are.
  static const String _resources =
      'final class Changes {\n'
      '  Future<void> close() async {}\n'
      '}\n'
      '\n'
      'final class Ticker {\n'
      '  void cancel() {}\n'
      '}\n';

  /// A file whose implementation has [members], then [below].
  static String _fileOf(String members, {String below = ''}) =>
      '${ServicesRuleTest.import}$_resources\n'
      'abstract interface class SyncService {}\n'
      '\n'
      '@Service()\n'
      'final class SyncServiceImpl extends ServiceImpl implements SyncService {\n'
      '$members'
      '}\n'
      '$below';

  Future<void> test_observableClosed() async {
    // Arrange
    final code = _fileOf(
      '  final ObservableBoolean _isSyncing = ObservableBoolean();\n'
      '\n'
      '  @override\n'
      '  Future<void> dispose() => _isSyncing.close();\n',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_releasedInHelper() async {
    // Arrange
    final code = _fileOf(
      '  final Changes _changes = Changes();\n'
      '\n'
      '  @override\n'
      '  Future<void> dispose() async {\n'
      '    await release();\n'
      '  }\n',
      below:
          '\n'
          'extension on SyncServiceImpl {\n'
          '  Future<void> release() => _changes.close();\n'
          '}\n',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_dependencyNotOwned() async {
    // Arrange
    final code = _fileOf(
      '  final ObservableBoolean _isSyncing;\n'
      '\n'
      '  SyncServiceImpl(this._isSyncing);\n',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_valueWithNothingToRelease() async {
    // Arrange
    final code = _fileOf('  final List<int> _items = <int>[];\n');

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_observableNeverClosed() async {
    // Arrange
    final code = _fileOf('  final ObservableBoolean _isSyncing = ObservableBoolean();\n');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^_isSyncing^ =']);
  }

  Future<void> test_timerNeverCancelled() async {
    // Arrange
    final code = _fileOf(
      '  Ticker? _ticker;\n'
      '  Ticker? _timer;\n'
      '\n'
      '  @override\n'
      '  Future<void> dispose() async {\n'
      '    _ticker?.cancel();\n'
      '  }\n',
    );

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['Ticker? ^_timer^;']);
  }

  Future<void> test_fixWritesDispose() async {
    // Arrange
    final code = _fileOf(
      '  final ObservableBoolean _isSyncing = ObservableBoolean();\n'
      '\n'
      '  @override\n'
      '  Future<void> init() async {}\n',
    );
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(CloseInDispose.new);

    // Assert
    expect(
      fixed,
      _fileOf(
        '  final ObservableBoolean _isSyncing = ObservableBoolean();\n'
        '\n'
        '  @override\n'
        '  Future<void> init() async {}\n'
        '\n'
        '  @override\n'
        '  Future<void> dispose() async {\n'
        '    await _isSyncing.close();\n'
        '  }\n',
      ),
    );
  }

  Future<void> test_fixAddsToBlock() async {
    // Arrange
    final code = _fileOf(
      '  final ObservableBoolean _isSyncing = ObservableBoolean();\n'
      '  Ticker? _timer;\n'
      '\n'
      '  @override\n'
      '  Future<void> dispose() async {\n'
      '    await _isSyncing.close();\n'
      '  }\n',
    );
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(CloseInDispose.new);

    // Assert
    expect(
      fixed,
      _fileOf(
        '  final ObservableBoolean _isSyncing = ObservableBoolean();\n'
        '  Ticker? _timer;\n'
        '\n'
        '  @override\n'
        '  Future<void> dispose() async {\n'
        '    await _isSyncing.close();\n'
        '    _timer?.cancel();\n'
        '  }\n',
      ),
    );
  }

  Future<void> test_fixTurnsArrowIntoBlock() async {
    // Arrange
    final code = _fileOf(
      '  final ObservableBoolean _isSyncing = ObservableBoolean();\n'
      '  final Changes _changes = Changes();\n'
      '\n'
      '  @override\n'
      '  Future<void> dispose() => _isSyncing.close();\n',
    );
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(CloseInDispose.new);

    // Assert
    expect(
      fixed,
      _fileOf(
        '  final ObservableBoolean _isSyncing = ObservableBoolean();\n'
        '  final Changes _changes = Changes();\n'
        '\n'
        '  @override\n'
        '  Future<void> dispose() async {\n'
        '    await _isSyncing.close();\n'
        '    await _changes.close();\n'
        '  }\n',
      ),
    );
  }

  Future<void> test_fixFillsEmptyDispose() async {
    // Arrange
    final code = _fileOf(
      '  final ObservableBoolean _isSyncing = ObservableBoolean();\n'
      '\n'
      '  @override\n'
      '  Future<void> dispose() async {}\n',
    );
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(CloseInDispose.new);

    // Assert
    expect(
      fixed,
      _fileOf(
        '  final ObservableBoolean _isSyncing = ObservableBoolean();\n'
        '\n'
        '  @override\n'
        '  Future<void> dispose() async {\n'
        '    await _isSyncing.close();\n'
        '  }\n',
      ),
    );
  }

  Future<void> test_fixMakesDisposeAsync() async {
    // Arrange
    final code = _fileOf(
      '  final ObservableBoolean _isSyncing = ObservableBoolean();\n'
      '  Ticker? _timer;\n'
      '\n'
      '  @override\n'
      '  Future<void> dispose() {\n'
      '    _timer?.cancel();\n'
      '  }\n',
    );
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(CloseInDispose.new);

    // Assert
    expect(
      fixed,
      _fileOf(
        '  final ObservableBoolean _isSyncing = ObservableBoolean();\n'
        '  Ticker? _timer;\n'
        '\n'
        '  @override\n'
        '  Future<void> dispose() async {\n'
        '    _timer?.cancel();\n'
        '    await _isSyncing.close();\n'
        '  }\n',
      ),
    );
  }
}
