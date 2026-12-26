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

import 'package:fiber_services_lints/src/rules/lifecycle/late_field_set_in_initialize.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/services_rule_test_base.dart';

void main() => defineReflectiveSuite(() => defineReflectiveTests(LateFieldSetInInitializeTest));

@reflectiveTest
final class LateFieldSetInInitializeTest extends ServicesRuleTest {
  static const String _file = 'src/tasks/task_service.dart';

  @override
  void setUp() {
    rule = LateFieldSetInInitialize();
    super.setUp();
  }

  /// A file whose implementation has [members], then [below].
  static String _fileOf({required String members, String below = ''}) =>
      '${ServicesRuleTest.import}'
      'abstract interface class TaskService {}\n'
      '\n'
      '@Service()\n'
      'final class TaskServiceImpl extends ServiceImpl implements TaskService {\n'
      '$members'
      '}\n'
      '$below';

  Future<void> test_setInInitialize() async {
    // Arrange
    final code = _fileOf(
      members:
          '  late final int _count;\n'
          '\n'
          '  @override\n'
          '  Future<void> initialize() async {\n'
          '    _count = 1;\n'
          '  }\n',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_setThroughThis() async {
    // Arrange
    final code = _fileOf(
      members:
          '  late int _count;\n'
          '\n'
          '  @override\n'
          '  Future<void> initialize() async {\n'
          '    this._count = 1;\n'
          '  }\n',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_setInHelperCalledByInitialize() async {
    // Arrange
    final code = _fileOf(
      members:
          '  late final int _count;\n'
          '\n'
          '  @override\n'
          '  Future<void> initialize() async {\n'
          '    load();\n'
          '  }\n',
      below:
          '\n'
          'extension on TaskServiceImpl {\n'
          '  void load() {\n'
          '    _count = 1;\n'
          '  }\n'
          '}\n',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_setInHelperOfAHelperCalledByInitialize() async {
    // Arrange
    final code = _fileOf(
      members:
          '  late final int _count;\n'
          '\n'
          '  @override\n'
          '  Future<void> initialize() async => load();\n',
      below:
          '\n'
          'extension on TaskServiceImpl {\n'
          '  void load() => setCount();\n'
          '\n'
          '  void setCount() => _count = 1;\n'
          '}\n',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_lateWithValue() async {
    // Arrange
    final code = _fileOf(members: '  late final List<int> _items = <int>[];\n');

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_noInitialize() async {
    // Arrange
    final code = _fileOf(members: '  late final int _count;\n');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^_count^;']);
  }

  Future<void> test_setInAnotherMember() async {
    // Arrange
    final code = _fileOf(
      members:
          '  late int _count;\n'
          '\n'
          '  @override\n'
          '  Future<void> initialize() async {}\n'
          '\n'
          '  void reset() {\n'
          '    _count = 0;\n'
          '  }\n',
    );

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^_count^;']);
  }

  Future<void> test_setInHelperNotCalledByInitialize() async {
    // Arrange
    final code = _fileOf(
      members:
          '  late final int _count;\n'
          '\n'
          '  @override\n'
          '  Future<void> initialize() async {}\n',
      below:
          '\n'
          'extension on TaskServiceImpl {\n'
          '  void load() {\n'
          '    _count = 1;\n'
          '  }\n'
          '}\n',
    );

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^_count^;']);
  }
}
