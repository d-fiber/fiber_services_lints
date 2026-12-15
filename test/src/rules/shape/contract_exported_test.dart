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

import 'package:fiber_services_lints/src/fixes/shape/export_contract.dart';
import 'package:fiber_services_lints/src/rules/shape/contract_exported.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ContractExportedTest);
  });
}

@reflectiveTest
final class ContractExportedTest extends ServicesRuleTest {
  static const String _file = 'src/tasks/task_service.dart';

  @override
  void setUp() {
    rule = ContractExported();
    super.setUp();
  }

  /// A file whose service has the annotation [annotation] and whose
  /// contract has [members].
  static String _fileOf({String annotation = '@Service()', String members = '  void add();\n'}) =>
      '${ServicesRuleTest.import}abstract interface class TaskService {\n$members}\n\n'
      '$annotation\n'
      'abstract base class TaskServiceImpl extends ServiceImpl implements TaskService {}\n';

  Future<void> test_exported() async {
    // Arrange
    write(file: 'test.dart', code: "export 'package:test/src/tasks/task_service.dart' show TaskService;\n");

    // Assert
    await assertInFile(file: _file, code: _fileOf());
  }

  Future<void> test_notExported() async {
    // Arrange
    write(file: 'test.dart', code: "export 'package:test/gen/services.g.dart';\n");

    // Assert
    await assertInFile(file: _file, code: _fileOf(), at: <String>['^TaskService^ {']);
  }

  Future<void> test_hidden() async {
    // Arrange
    write(file: 'test.dart', code: "export 'package:test/src/tasks/task_service.dart' hide TaskService;\n");

    // Assert
    await assertInFile(file: _file, code: _fileOf(), at: <String>['^TaskService^ {']);
  }

  Future<void> test_internalOrEmpty() async {
    // Arrange
    write(file: 'test.dart', code: "export 'package:test/gen/services.g.dart';\n");
    write(
      file: 'src/other/other_service.dart',
      code: _fileOf(members: ''),
    );

    // Assert
    await assertInFile(
      file: _file,
      code: _fileOf(annotation: '@Service(isInternal: true)'),
    );
  }

  Future<void> test_noLibrary() async {
    // Assert
    await assertInFile(file: _file, code: _fileOf());
  }

  Future<void> test_fixWritesTheExportInOrder() async {
    // Arrange
    const barrel =
        "export 'package:test/gen/services.g.dart';\n"
        "export 'package:test/src/zones/zone_service.dart' show ZoneService;\n";
    final written = newFile('$testPackageLibPath/test.dart', barrel);
    final unit = await resolve(file: _file, code: _fileOf());

    // Act
    final fixed = await FixRunner(unit).fixIn(factory: ExportContract.new, path: written.path, content: barrel);

    // Assert
    expect(
      fixed,
      "export 'package:test/gen/services.g.dart';\n"
      "export 'package:test/src/tasks/task_service.dart' show TaskService;\n"
      "export 'package:test/src/zones/zone_service.dart' show ZoneService;\n",
    );
  }

  Future<void> test_fixAddsToTheShownNames() async {
    // Arrange
    const barrel = "export 'package:test/src/tasks/task_service.dart' show TaskFilter;\n";
    final written = newFile('$testPackageLibPath/test.dart', barrel);
    final unit = await resolve(file: _file, code: '${_fileOf()}\nenum TaskFilter { all }\n');

    // Act
    final fixed = await FixRunner(unit).fixIn(factory: ExportContract.new, path: written.path, content: barrel);

    // Assert
    expect(fixed, "export 'package:test/src/tasks/task_service.dart' show TaskFilter, TaskService;\n");
  }

  Future<void> test_fixWritesTheExportLast() async {
    // Arrange
    const barrel = "export 'package:test/gen/services.g.dart';\n";
    final written = newFile('$testPackageLibPath/test.dart', barrel);
    final unit = await resolve(file: _file, code: _fileOf());

    // Act
    final fixed = await FixRunner(unit).fixIn(factory: ExportContract.new, path: written.path, content: barrel);

    // Assert
    expect(
      fixed,
      "export 'package:test/gen/services.g.dart';\n"
      "export 'package:test/src/tasks/task_service.dart' show TaskService;\n",
    );
  }
}
