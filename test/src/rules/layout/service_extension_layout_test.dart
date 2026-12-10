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

import 'package:fiber_services_lints/src/rules/layout/service_extension_layout.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ServiceExtensionLayoutTest);
  });
}

@reflectiveTest
final class ServiceExtensionLayoutTest extends ServicesRuleTest {
  static const String _file = 'src/tasks/task_service.dart';

  static const String _contract = 'abstract interface class TaskService {}\n';

  static const String _impl =
      '@Service()\n'
      'final class TaskServiceImpl extends ServiceImpl implements TaskService {}\n';

  static const String _extension = 'extension on TaskServiceImpl {\n  void reload() {}\n}\n';

  @override
  void setUp() {
    rule = ServiceExtensionLayout();
    super.setUp();
  }

  Future<void> test_unnamedRightBelow() async {
    // Arrange
    const code = '${ServicesRuleTest.import}$_contract\n$_impl\n$_extension';

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_named() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}$_contract\n$_impl\n'
        'extension TaskHelpers on TaskServiceImpl {}\n';

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['TaskHelpers']);
  }

  Future<void> test_aboveTheService() async {
    // Arrange
    const code = '${ServicesRuleTest.import}$_extension\n$_contract\n$_impl';

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['extension']);
  }

  Future<void> test_notRightBelow() async {
    // Arrange
    const code = '${ServicesRuleTest.import}$_contract\n$_impl\nconst int _step = 1;\n\n$_extension';

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['extension']);
  }

  Future<void> test_secondExtension() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}$_contract\n$_impl\n$_extension\n'
        'extension on TaskServiceImpl {\n  void clear() {}\n}\n';

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^extension^ on TaskServiceImpl {\n  void clear']);
  }

  Future<void> test_extensionOnAnotherType() async {
    // Arrange
    const code = '${ServicesRuleTest.import}$_contract\n$_impl\nextension TaskCount on int {}\n';

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_twoServicesWithTheirExtensions() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}$_contract\n$_impl\n$_extension\n'
        '@Service()\n'
        'final class LocalTaskServiceImpl extends ServiceImpl implements TaskService {}\n'
        '\n'
        'extension on LocalTaskServiceImpl {}\n';

    // Assert
    await assertInFile(file: _file, code: code);
  }
}
