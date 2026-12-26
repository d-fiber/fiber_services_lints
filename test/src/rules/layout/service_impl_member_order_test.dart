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

import 'package:fiber_services_lints/src/fixes/layout/order_service_impl_members.dart';
import 'package:fiber_services_lints/src/rules/layout/service_impl_member_order.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() => defineReflectiveSuite(() => defineReflectiveTests(ServiceImplMemberOrderTest));

@reflectiveTest
final class ServiceImplMemberOrderTest extends ServicesRuleTest {
  static const String _file = 'src/tasks/task_service.dart';
  static const String _contract = '''
abstract interface class TaskService {
  int get count;

  void add();

  void remove();
}

''';
  static const String _dependency = '  final int _step;\n';
  static const String _constructor = '  TaskServiceImpl(this._step);\n';
  static const String _field = '  int _count = 0;\n';
  static const String _count = '  @override\n  int get count => _count;\n';
  static const String _add = '  @override\n  void add() => _count += _step;\n';
  static const String _remove = '  @override\n  void remove() => _count -= _step;\n';
  static const String _initialize = '  @override\n  Future<void> initialize() async {}\n';
  static const String _timer = '  Timer? _syncTimer;\n';
  static const String _subscription = '  StreamSubscription<int>? _countSub;\n';

  @override
  void setUp() {
    rule = ServiceImplMemberOrder();
    super.setUp();
  }

  /// The file whose `TaskServiceImpl` declares [members], each separated by
  /// a blank line.
  static String _fileOf(List<String> members) =>
      "${members.any((member) => member.contains('Timer') || member.contains('Stream')) ? "import 'dart:async';\n\n" : ''}"
      '${ServicesRuleTest.import}$_contract'
      '@Service()\n'
      'final class TaskServiceImpl extends ServiceImpl implements TaskService {\n'
      '${members.join('\n')}'
      '}\n';

  Future<void> test_inOrder() async {
    // Arrange
    final code = _fileOf(<String>[_dependency, _constructor, _field, _count, _add, _remove, _initialize, _timer]);

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_inOrderWithAnotherOverrideAndAStaticField() async {
    // Arrange
    final code = _fileOf(<String>[
      _dependency,
      _constructor,
      '  static const int max = 9;\n',
      _field,
      _count,
      _add,
      _remove,
      '  @override\n  String toString() => "tasks";\n',
      _initialize,
      _timer,
    ]);

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_dependencyBelowTheConstructor() async {
    // Arrange
    final code = _fileOf(<String>[_constructor, _dependency, _field, _count, _add, _remove]);

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^_step^;']);
  }

  Future<void> test_fieldAboveTheConstructor() async {
    // Arrange
    final code = _fileOf(<String>[_dependency, _field, _constructor, _count, _add, _remove]);

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^TaskServiceImpl^(this']);
  }

  Future<void> test_subscriptionLast() async {
    // Arrange
    final code = _fileOf(<String>[
      _dependency,
      _constructor,
      _field,
      _count,
      _add,
      _remove,
      _initialize,
      _timer,
      _subscription,
    ]);

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_subscriptionAboveTheTimerIsLeftToItsOwnRule() async {
    // Arrange
    final code = _fileOf(<String>[
      _dependency,
      _constructor,
      _field,
      _subscription,
      _count,
      _add,
      _remove,
      _initialize,
      _timer,
    ]);

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_fieldBelowAMember() async {
    // Arrange
    final code = _fileOf(<String>[_dependency, _constructor, _count, _field, _add, _remove]);

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^_count^ = 0']);
  }

  Future<void> test_outOfTheOrderOfTheContract() async {
    // Arrange
    final code = _fileOf(<String>[_dependency, _constructor, _field, _count, _remove, _add]);

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^add^() => _count +=']);
  }

  Future<void> test_initializeAboveTheContract() async {
    // Arrange
    final code = _fileOf(<String>[_dependency, _constructor, _field, _initialize, _count, _add, _remove]);

    // Assert
    await assertInFile(
      file: _file,
      code: code,
      at: <String>['^count^ => _count', '^add^() => _count +=', '^remove^() => _count -='],
    );
  }

  Future<void> test_timerAboveInitialize() async {
    // Arrange
    final code = _fileOf(<String>[_dependency, _constructor, _field, _count, _add, _remove, _timer, _initialize]);

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^initialize^()']);
  }

  Future<void> test_helpersLeftAlone() async {
    // Arrange
    final code = _fileOf(<String>[
      _dependency,
      _constructor,
      '  void _reset() => _count = 0;\n',
      _field,
      _count,
      _add,
      _remove,
    ]);

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_classThatIsNotAService() async {
    // Arrange
    const code = 'final class Cache {\n  Cache(this._size);\n\n  final int _size;\n}\n';

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_fixOrdersTheClass() async {
    // Arrange
    final code = _fileOf(<String>[
      '  late final int _database;\n  int _count = 0;\n',
      _timer,
      _constructor,
      _remove,
      _initialize,
      '  /// What each add counts.\n  final int _step;\n',
      _add,
      _count,
    ]);
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(OrderServiceImplMembers.new);

    // Assert
    expect(
      fixed,
      _fileOf(<String>[
        '  /// What each add counts.\n  final int _step;\n',
        _constructor,
        '  late final int _database;\n  int _count = 0;\n',
        _count,
        _add,
        _remove,
        _initialize,
        _timer,
      ]),
    );
  }

  Future<void> test_fixKeepsTheSubscriptionsLast() async {
    // Arrange
    final code = _fileOf(<String>[
      _subscription,
      _dependency,
      _constructor,
      _count,
      _add,
      _remove,
      _timer,
      _initialize,
    ]);
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(OrderServiceImplMembers.new);

    // Assert
    expect(
      fixed,
      _fileOf(<String>[_dependency, _constructor, _count, _add, _remove, _initialize, _timer, _subscription]),
    );
  }
}
