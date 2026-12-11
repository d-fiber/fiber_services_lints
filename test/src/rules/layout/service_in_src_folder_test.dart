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

import 'package:fiber_services_lints/src/rules/layout/service_in_src_folder.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ServiceInSrcFolderTest);
  });
}

@reflectiveTest
final class ServiceInSrcFolderTest extends ServicesRuleTest {
  static const String _clock =
      '${ServicesRuleTest.import}'
      'abstract interface class ClockService {}\n'
      '\n'
      '@Service(isInternal: true)\n'
      'final class ClockServiceImpl extends ServiceImpl implements ClockService {}\n';

  @override
  void setUp() {
    rule = ServiceInSrcFolder();
    super.setUp();
  }

  Future<void> test_serviceInSrc() async {
    // Arrange
    const code = _clock;

    // Assert
    await assertInFile(file: 'src/clock/clock_service.dart', code: code);
  }

  Future<void> test_serviceInModels() async {
    // Arrange
    const code = _clock;

    // Assert
    await assertInFile(
      file: 'models/clock/clock_service.dart',
      code: code,
      at: <String>['^ClockService^ {}', 'ClockServiceImpl'],
    );
  }

  Future<void> test_contractAloneInModels() async {
    // Arrange
    const code = 'abstract interface class SyncService {}\n';

    // Assert
    await assertInFile(file: 'models/cloud/sync_service.dart', code: code, at: <String>['SyncService']);
  }

  Future<void> test_serviceWithoutAnnotationInModels() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}'
        'final class LaunchCounter extends ServiceImpl {}\n';

    // Assert
    await assertInFile(file: 'models/stats/launch_counter.dart', code: code, at: <String>['LaunchCounter']);
  }

  Future<void> test_modelsInModels() async {
    // Arrange
    const code =
        'final class Task {}\n'
        '\n'
        'final class TaskService {}\n'
        '\n'
        'abstract final class TaskLimits {}\n';

    // Assert
    await assertInFile(file: 'models/tasks/task.dart', code: code);
  }

  Future<void> test_generatedFileInModels() async {
    // Arrange
    const code = _clock;

    // Assert
    await assertInFile(file: 'models/clock/clock_service.g.dart', code: code);
  }
}
