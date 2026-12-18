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

import 'package:fiber_services_lints/src/rules/layout/only_service_files_in_src.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(OnlyServiceFilesInSrcTest);
  });
}

@reflectiveTest
final class OnlyServiceFilesInSrcTest extends ServicesRuleTest {
  static const String _service =
      '${ServicesRuleTest.import}'
      "part 'backup_schedule.dart';\n"
      '\n'
      'abstract interface class BackupService {}\n'
      '\n'
      '@Service()\n'
      'final class BackupServiceImpl extends ServiceImpl implements BackupService {}\n';

  @override
  void setUp() {
    rule = OnlyServiceFilesInSrc();
    super.setUp();
  }

  Future<void> test_serviceFile() async {
    // Arrange
    write(file: 'src/backup/backup_schedule.dart', code: "part of 'backup_service.dart';\n");

    // Assert
    await assertInFile(file: 'src/backup/backup_service.dart', code: _service);
  }

  Future<void> test_partOfAServiceFile() async {
    // Arrange
    write(file: 'src/backup/backup_service.dart', code: _service);
    const code = "part of 'backup_service.dart';\n\nconst Duration backupEvery = Duration(hours: 24);\n";

    // Assert
    await assertInFile(
      file: 'src/backup/backup_schedule.dart',
      code: code,
      at: <String>["^part of 'backup_service.dart';^"],
    );
  }

  Future<void> test_functionsAndVariables() async {
    // Arrange
    const code = 'final class Cost {}\n\nint costOf(int value) => value;\n\nconst int maxCost = 3;\n';

    // Assert
    await assertInFile(file: 'src/tasks/task_cost.dart', code: code, at: <String>['^costOf^']);
  }

  Future<void> test_variableFirst() async {
    // Arrange
    const code = 'const int maxCost = 3;\n';

    // Assert
    await assertInFile(file: 'src/tasks/task_cost.dart', code: code, at: <String>['^maxCost^']);
  }

  Future<void> test_onlyTypes() async {
    // Arrange
    const code = 'final class Cost {}\n';

    // Assert
    await assertInFile(file: 'src/tasks/task_cost.dart', code: code);
  }

  Future<void> test_outsideSrc() async {
    // Arrange
    const code = 'int costOf(int value) => value;\n';

    // Assert
    await assertInFile(file: 'models/tasks/task_cost.dart', code: code);
  }
}
