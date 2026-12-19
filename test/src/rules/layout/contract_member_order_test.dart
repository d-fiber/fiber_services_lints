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

import 'package:fiber_services_lints/src/fixes/layout/order_contract_members.dart';
import 'package:fiber_services_lints/src/rules/layout/contract_member_order.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ContractMemberOrderTest);
  });
}

@reflectiveTest
final class ContractMemberOrderTest extends ServicesRuleTest {
  static const String _file = 'src/tasks/task_service.dart';

  static const String _tasks = '  /// The tasks.\n  Observable<List<String>> get tasks;\n';

  static const String _limit = '  int get limit;\n';

  static const String _find = '  String? find(int id);\n';

  static const String _count = '  Future<int> count();\n';

  static const String _add = '  /// Adds a task.\n  Future<void> add(String title);\n';

  static const String _clear = '  void clear();\n';

  @override
  void setUp() {
    rule = ContractMemberOrder();
    super.setUp();
  }

  /// The file whose contract `TaskService` declares [members], each
  /// separated by a blank line.
  static String _fileOf(List<String> members) =>
      '${ServicesRuleTest.import}'
      'abstract interface class TaskService {\n'
      '${members.join('\n')}'
      '}\n\n'
      '@Service()\n'
      'final class TaskServiceImpl extends ServiceImpl implements TaskService {\n'
      '  @override\n  Observable<List<String>> get tasks => ObservableObject<List<String>>();\n\n'
      '  @override\n  int get limit => 0;\n\n'
      '  @override\n  String? find(int id) => null;\n\n'
      '  @override\n  Future<int> count() async => 0;\n\n'
      '  @override\n  Future<void> add(String title) async {}\n\n'
      '  @override\n  void clear() {}\n'
      '}\n';

  Future<void> test_inOrder() async {
    // Arrange
    final code = _fileOf(<String>[_tasks, _limit, _find, _count, _add, _clear]);

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_methodsThatChangeInAnyOrder() async {
    // Arrange
    final code = _fileOf(<String>[_tasks, _limit, _count, _find, _clear, _add]);

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_observableBelowAMethod() async {
    // Arrange
    final code = _fileOf(<String>[_limit, _tasks, _find, _count, _add, _clear]);

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^tasks^;']);
  }

  Future<void> test_getterBelowAMethodThatReturnsAValue() async {
    // Arrange
    final code = _fileOf(<String>[_tasks, _find, _limit, _count, _add, _clear]);

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^limit^;']);
  }

  Future<void> test_methodThatReturnsAValueBelowOneThatChanges() async {
    // Arrange
    final code = _fileOf(<String>[_tasks, _limit, _find, _clear, _count, _add]);

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^count^()']);
  }

  Future<void> test_abstractFieldIsAGetter() async {
    // Arrange
    final code = _fileOf(<String>[_tasks, _find, '  abstract final int limit;\n', _count, _add, _clear]);

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['final int ^limit^;']);
  }

  Future<void> test_messageNamesTheMembers() async {
    // Arrange
    final code = _fileOf(<String>[_tasks, _limit, _clear, _find, _count, _add]);

    // Act
    final unit = await resolve(file: _file, code: code);

    // Assert
    expect(
      unit.diagnostics
          .where((diagnostic) => diagnostic.diagnosticCode.type.name == 'LINT')
          .map((diagnostic) => diagnostic.message),
      <String>[
        "'find' is a method that returns a value, so it comes above 'clear'.",
        "'count' is a method that returns a value, so it comes above 'clear'.",
      ],
    );
  }

  Future<void> test_contractOfAnotherFileIsLeftAlone() async {
    // Arrange
    final code = 'abstract interface class Reader {\n  void clear();\n\n  int get limit;\n}\n';

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_fixOrdersTheContract() async {
    // Arrange
    final unit = await resolve(file: _file, code: _fileOf(<String>[_add, _clear, _count, _tasks, _find, _limit]));

    // Act
    final fixed = await FixRunner(unit).fix(OrderContractMembers.new);

    // Assert
    expect(fixed, _fileOf(<String>[_tasks, _limit, _count, _find, _add, _clear]));
  }
}
