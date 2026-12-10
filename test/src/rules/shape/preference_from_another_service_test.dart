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

import 'package:fiber_services_lints/src/rules/shape/preference_from_another_service.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(PreferenceFromAnotherServiceTest);
  });
}

@reflectiveTest
final class PreferenceFromAnotherServiceTest extends ServicesRuleTest {
  @override
  void setUp() {
    rule = PreferenceFromAnotherService();
    super.setUp();
  }

  Future<void> test_ownPreference() async {
    // Arrange
    const code =
        "${ServicesRuleTest.import}final PreferenceBoolean showDone = PreferenceBoolean(key: 'show_done');\n\n"
        'abstract interface class TaskService {}\n\n'
        '@Service()\n'
        'final class TaskServiceImpl extends ServiceImpl implements TaskService {\n'
        '  Future<void> hide() => showDone.set(false);\n'
        '}\n';

    // Assert
    await assertInFile(file: 'src/tasks/task_service.dart', code: code);
  }

  Future<void> test_preferenceOfAnotherService() async {
    // Arrange
    write(
      file: 'src/tasks/task_service.dart',
      code: "${ServicesRuleTest.import}final PreferenceBoolean showDone = PreferenceBoolean(key: 'show_done');\n",
    );
    const code =
        "${ServicesRuleTest.import}import 'package:test/src/tasks/task_service.dart';\n\n"
        'abstract interface class SyncService {}\n\n'
        '@Service()\n'
        'final class SyncServiceImpl extends ServiceImpl implements SyncService {\n'
        '  bool get isShown => showDone.value;\n'
        '}\n';

    // Assert
    await assertInFile(file: 'src/cloud/sync_service.dart', code: code, at: <String>['^showDone^.value']);
  }
}
