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

import 'package:fiber_services_lints/src/rules/lifecycle/service_single_database_open.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ServiceSingleDatabaseOpenTest);
  });
}

@reflectiveTest
final class ServiceSingleDatabaseOpenTest extends ServicesRuleTest {
  static const String _file = 'src/tasks/task_service.dart';

  static const String _tables =
      'final class ServicesTables {\n'
      '  static Future<ServicesTables> open() async => ServicesTables();\n'
      '}\n';

  @override
  void setUp() {
    rule = ServiceSingleDatabaseOpen();
    super.setUp();
    write(file: 'gen/database/tables.g.dart', code: '${_tables}Future<void> again() => ServicesTables.open();\n');
  }

  static String _serviceOf(String name) =>
      '${ServicesRuleTest.import}'
      "import 'package:test/gen/database/tables.g.dart';\n"
      '\n'
      'abstract interface class ${name}Service {}\n'
      '\n'
      '@Service()\n'
      'final class ${name}ServiceImpl extends ServiceImpl implements ${name}Service {\n'
      '  late final ServicesTables _database;\n'
      '\n'
      '  @override\n'
      '  Future<void> init() async {\n'
      '    _database = await ServicesTables.open();\n'
      '    print(_database);\n'
      '  }\n'
      '}\n';

  Future<void> test_oneOpen() async {
    // Assert
    await assertInFile(file: _file, code: _serviceOf('Task'));
  }

  Future<void> test_openedInAnotherFile() async {
    // Arrange
    write(file: 'src/drafts/draft_service.dart', code: _serviceOf('Draft'));

    // Assert
    await assertInFile(file: _file, code: _serviceOf('Task'), at: <String>['ServicesTables.open()']);
  }
}
