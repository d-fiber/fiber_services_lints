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

import 'package:fiber_services_lints/src/fixes/shape/export_only_contracts.dart';
import 'package:fiber_services_lints/src/rules/shape/barrel_exports_contracts.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/event_service_file.dart';
import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(BarrelExportsContractsTest);
  });
}

@reflectiveTest
final class BarrelExportsContractsTest extends ServicesRuleTest {
  static const String _barrel = 'test.dart';

  @override
  void setUp() {
    rule = BarrelExportsContracts();
    super.setUp();
    write(
      file: 'src/tasks/task_service.dart',
      code:
          '${ServicesRuleTest.import}abstract interface class TaskService {\n  void add();\n}\n\n'
          '@Service()\n'
          'final class TaskServiceImpl extends ServiceImpl implements TaskService {\n'
          '  @override\n'
          '  void add() {}\n'
          '}\n',
    );
    write(
      file: 'src/clock/clock_service.dart',
      code:
          '${ServicesRuleTest.import}abstract interface class LocalClockService {}\n\n'
          '@Service(isInternal: true)\n'
          'final class LocalClockServiceImpl extends ServiceImpl implements LocalClockService {}\n',
    );
    write(
      file: 'src/weather/weather_service.dart',
      code: '${ServicesRuleTest.import}@Service()\nfinal class WeatherService extends ServiceImpl {}\n',
    );
    write(file: 'src/tasks/task_draft.dart', code: 'final class TaskDraft {}\n');
    write(file: 'models/tasks/task.dart', code: 'final class Task {}\n');
    write(
      file: 'models/tasks/task_row.dart',
      code: "${ServicesRuleTest.import}@Table(name: 'items')\nfinal class TaskRow {}\n",
    );
    write(file: 'gen/services.g.dart', code: 'abstract final class Services {}\n');
    write(file: 'gen/database/tables.g.dart', code: 'final class ServicesTables {}\n');
  }

  Future<void> test_contractsAndModels() async {
    // Arrange
    const code =
        "export 'package:test/gen/services.g.dart';\n"
        "export 'package:test/models/tasks/task.dart';\n"
        "export 'package:test/src/tasks/task_service.dart' show TaskService;\n";

    // Assert
    await assertInFile(file: _barrel, code: code);
  }

  Future<void> test_serviceReadAsItself() async {
    // Arrange
    const code = "export 'package:test/src/weather/weather_service.dart' show WeatherService;\n";

    // Assert
    await assertInFile(file: _barrel, code: code);
  }

  Future<void> test_serviceFileWithoutShow() async {
    // Arrange
    const code = "export 'package:test/src/tasks/task_service.dart';\n";

    // Assert
    await assertInFile(file: _barrel, code: code, at: <String>["'package:test/src/tasks/task_service.dart'"]);
  }

  Future<void> test_implementationShown() async {
    // Arrange
    const code = "export 'package:test/src/tasks/task_service.dart' show TaskService, TaskServiceImpl;\n";

    // Assert
    await assertInFile(file: _barrel, code: code, at: <String>["'package:test/src/tasks/task_service.dart'"]);
  }

  Future<void> test_internalServiceAndOtherFiles() async {
    // Arrange
    const code =
        "export 'package:test/gen/database/tables.g.dart';\n"
        "export 'package:test/models/tasks/task_row.dart';\n"
        "export 'package:test/src/clock/clock_service.dart' show LocalClockService;\n"
        "export 'package:test/src/tasks/task_draft.dart';\n";

    // Assert
    await assertInFile(
      file: _barrel,
      code: code,
      at: <String>[
        "'package:test/gen/database/tables.g.dart'",
        "'package:test/models/tasks/task_row.dart'",
        "'package:test/src/clock/clock_service.dart'",
        "'package:test/src/tasks/task_draft.dart'",
      ],
    );
  }

  Future<void> test_fixShowsTheContract() async {
    // Arrange
    const code = "export 'package:test/src/tasks/task_service.dart' show TaskServiceImpl;\n";
    final unit = await resolve(file: _barrel, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(ExportOnlyContracts.new);

    // Assert
    expect(fixed, "export 'package:test/src/tasks/task_service.dart' show TaskService;\n");
  }

  Future<void> test_fixRemovesTheInternalService() async {
    // Arrange
    const code =
        "export 'package:test/models/tasks/task.dart';\n"
        "export 'package:test/src/clock/clock_service.dart';\n";
    final unit = await resolve(file: _barrel, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(ExportOnlyContracts.new);

    // Assert
    expect(fixed, "export 'package:test/models/tasks/task.dart';\n");
  }

  Future<void> test_eventShown() async {
    // Arrange
    EventServiceFile.writeGenerated(this);
    write(file: EventServiceFile.path, code: EventServiceFile.emitter());
    const code = "export 'package:test/src/payments/payment_service.dart' show PaymentService, PaymentSucceeded;\n";

    // Assert
    await assertInFile(file: _barrel, code: code, at: <String>["'package:test/src/payments/payment_service.dart'"]);
  }
}
