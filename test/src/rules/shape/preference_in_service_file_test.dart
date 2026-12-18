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

import 'package:fiber_services_lints/src/rules/shape/preference_in_service_file.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(PreferenceInServiceFileTest);
  });
}

@reflectiveTest
final class PreferenceInServiceFileTest extends ServicesRuleTest {
  static const String _file = 'src/tasks/task_service.dart';

  static const String _service =
      'abstract interface class TaskService {}\n\n'
      '@Service()\n'
      'final class TaskServiceImpl extends ServiceImpl implements TaskService {\n'
      '  bool get isShown => _showDone.value;\n'
      '}\n';

  @override
  void setUp() {
    rule = PreferenceInServiceFile();
    super.setUp();
  }

  Future<void> test_topLevelFinalOfTheServiceFile() async {
    // Arrange
    const code =
        "${ServicesRuleTest.import}final PreferenceBoolean _showDone = PreferenceBoolean(key: 'show_done');\n\n"
        '$_service';

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_notFinal() async {
    // Arrange
    const code =
        "${ServicesRuleTest.import}PreferenceBoolean _showDone = PreferenceBoolean(key: 'show_done');\n\n"
        '$_service';

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^_showDone^ =']);
  }

  Future<void> test_classOfPreferences() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}abstract final class AppPreferences {\n'
        "  static final PreferenceBoolean showDone = PreferenceBoolean(key: 'show_done');\n"
        '}\n';

    // Assert
    await assertInFile(file: 'models/settings/app_preferences.dart', code: code, at: <String>['^showDone^ =']);
  }

  Future<void> test_fieldOfAnImplementation() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}abstract interface class TaskService {}\n\n'
        '@Service()\n'
        'final class TaskServiceImpl extends ServiceImpl implements TaskService {\n'
        "  static final PreferenceBoolean _showDone = PreferenceBoolean(key: 'show_done');\n"
        '\n'
        '  bool get isShown => _showDone.value;\n'
        '}\n';

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^_showDone^ =']);
  }

  Future<void> test_topLevelOfAModel() async {
    // Arrange
    const code = "${ServicesRuleTest.import}final PreferenceBoolean showDone = PreferenceBoolean(key: 'show_done');\n";

    // Assert
    await assertInFile(file: 'models/settings/show_done.dart', code: code, at: <String>['^showDone^ =']);
  }

  Future<void> test_preferenceOfTheInitFile() async {
    // Arrange
    const code =
        "${ServicesRuleTest.import}final PreferenceBoolean _lastLaunch = PreferenceBoolean(key: 'init.last_launch');\n";

    // Assert
    await assertInFile(file: 'init.dart', code: code);
  }
}
