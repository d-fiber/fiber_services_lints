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

import 'package:fiber_services_lints/src/fixes/shape/move_to_service_extension.dart';
import 'package:fiber_services_lints/src/rules/shape/service_helpers_in_extension.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() => defineReflectiveSuite(() => defineReflectiveTests(ServiceHelpersInExtensionTest));

@reflectiveTest
final class ServiceHelpersInExtensionTest extends ServicesRuleTest {
  static const String _file = 'src/tasks/task_service.dart';
  static const String _contract = '''
abstract interface class TaskService {
  int get count;

  void add();
}

''';

  @override
  void setUp() {
    rule = ServiceHelpersInExtension();
    super.setUp();
  }

  /// The file of [members], the body of `TaskServiceImpl`, and of [below],
  /// what follows the class.
  static String _fileOf({required String members, String below = ''}) =>
      '${ServicesRuleTest.import}$_contract'
      '@Service()\n'
      'final class TaskServiceImpl extends ServiceImpl implements TaskService {\n'
      '$members'
      '}\n'
      '$below';

  Future<void> test_onlyOverrides() async {
    // Arrange
    final code = _fileOf(
      members:
          '  static const int step = 1;\n'
          '  int _count = 0;\n'
          '\n'
          '  TaskServiceImpl();\n'
          '\n'
          '  @override\n'
          '  int get count => _count;\n'
          '\n'
          '  @override\n'
          '  void add() => _count += step;\n'
          '\n'
          '  @override\n'
          '  Future<void> initialize() async {}\n'
          '\n'
          '  @override\n'
          '  String toString() => "TaskServiceImpl";\n',
      below: '\nextension on TaskServiceImpl {\n  void reset() => _count = 0;\n}\n',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_overrideWithoutAnnotation() async {
    // Arrange
    final code = _fileOf(members: '  int get count => 0;\n\n  void add() {}\n');

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_helpers() async {
    // Arrange
    final code = _fileOf(
      members:
          '  @override\n'
          '  int get count => _total;\n'
          '\n'
          '  @override\n'
          '  void add() => _reload();\n'
          '\n'
          '  int get _total => 0;\n'
          '\n'
          '  void _reload() {}\n'
          '\n'
          '  static int _twice(int value) => value * 2;\n'
          '\n'
          '  void clear() {}\n',
    );

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^_total^ =>', '^_reload^() {}', '_twice', 'clear']);
  }

  Future<void> test_publicMembersOfAServiceWithoutContract() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}'
        '@Service()\n'
        'final class WeatherService extends ServiceImpl {\n'
        '  bool get isStale => _age > 3;\n'
        '\n'
        '  Future<void> refresh() async {}\n'
        '\n'
        '  int get _age => 0;\n'
        '}\n';

    // Assert
    await assertInFile(file: 'src/weather/weather_service.dart', code: code, at: <String>['int get ^_age^']);
  }

  Future<void> test_classThatIsNotAService() async {
    // Arrange
    const code = 'final class Cache {\n  void _reload() {}\n}\n';

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_fixCreatesTheExtension() async {
    // Arrange
    final code = _fileOf(
      members:
          '  @override\n'
          '  int get count => 0;\n'
          '\n'
          '  @override\n'
          '  void add() => _reload();\n'
          '\n'
          '  void _reload() {}\n',
    );
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(MoveToServiceExtension.new);

    // Assert
    expect(
      fixed,
      _fileOf(
        members:
            '  @override\n'
            '  int get count => 0;\n'
            '\n'
            '  @override\n'
            '  void add() => reload();\n',
      ).replaceFirst(RegExp(r'}\n$'), '}\n\nextension on TaskServiceImpl {\n  void reload() {}\n}\n'),
    );
  }

  Future<void> test_fixAddsToTheExtensionAndDropsStatic() async {
    // Arrange
    final code = _fileOf(
      members:
          '  @override\n'
          '  int get count => _twice(1);\n'
          '\n'
          '  static int _twice(int value) => value * 2;\n'
          '\n'
          '  @override\n'
          '  void add() => print(TaskServiceImpl._twice(2));\n',
      below: '\nextension on TaskServiceImpl {\n  void reload() {}\n}\n',
    );
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(MoveToServiceExtension.new);

    // Assert
    expect(
      fixed,
      _fileOf(
        members:
            '  @override\n'
            '  int get count => twice(1);\n'
            '\n'
            '  @override\n'
            '  void add() => print(twice(2));\n',
        below: '\nextension on TaskServiceImpl {\n  void reload() {}\n\n  int twice(int value) => value * 2;\n}\n',
      ),
    );
  }

  Future<void> test_fixKeepsTheUnderscoreOfAUsedName() async {
    // Arrange
    final code = _fileOf(
      members:
          '  @override\n'
          '  int get count => _add();\n'
          '\n'
          '  @override\n'
          '  void add() {}\n'
          '\n'
          '  int _add() => 1;\n',
    );
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(MoveToServiceExtension.new);

    // Assert
    expect(fixed, contains('extension on TaskServiceImpl {\n  int _add() => 1;\n}\n'));
  }

  Future<void> test_noFixForAUseWithoutInstance() async {
    // Arrange
    final code = _fileOf(
      members:
          '  static final int start = _first();\n'
          '\n'
          '  @override\n'
          '  int get count => 0;\n'
          '\n'
          '  @override\n'
          '  void add() {}\n'
          '\n'
          '  static int _first() => 1;\n',
    );
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(MoveToServiceExtension.new);

    // Assert
    expect(fixed, code);
  }

  Future<void> test_noFixForAStaticReadByItsBareName() async {
    // Arrange
    final code = _fileOf(
      members:
          '  static const int _step = 1;\n'
          '\n'
          '  @override\n'
          '  int get count => 0;\n'
          '\n'
          '  @override\n'
          '  void add() => _next();\n'
          '\n'
          '  int _next() => _step;\n',
    );
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(MoveToServiceExtension.new);

    // Assert
    expect(fixed, code);
  }

  Future<void> test_fixMovesAFirstHelperIntoAnEmptyExtension() async {
    // Arrange
    final code = _fileOf(
      members:
          '  void _reload() {}\n'
          '\n'
          '  @override\n'
          '  int get count => 0;\n'
          '\n'
          '  @override\n'
          '  void add() => _reload();\n',
      below: '\nextension on TaskServiceImpl {}\n',
    );
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(MoveToServiceExtension.new);

    // Assert
    expect(
      fixed,
      _fileOf(
        members:
            '  @override\n'
            '  int get count => 0;\n'
            '\n'
            '  @override\n'
            '  void add() => reload();\n',
        below: '\nextension on TaskServiceImpl {\n  void reload() {}\n}\n',
      ),
    );
  }
}
