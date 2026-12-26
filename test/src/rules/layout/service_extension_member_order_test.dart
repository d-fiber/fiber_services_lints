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

import 'package:fiber_services_lints/src/fixes/layout/order_service_extension_members.dart';
import 'package:fiber_services_lints/src/rules/layout/service_extension_member_order.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() => defineReflectiveSuite(() => defineReflectiveTests(ServiceExtensionMemberOrderTest));

@reflectiveTest
final class ServiceExtensionMemberOrderTest extends ServicesRuleTest {
  static const String _file = 'src/sync/sync_service.dart';
  static const String _class =
      'abstract interface class SyncService {\n'
      '  Future<void> sync();\n'
      '}\n\n'
      '@Service()\n'
      'final class SyncServiceImpl extends ServiceImpl implements SyncService {\n'
      '  @override\n'
      '  Future<void> sync() => uploadTasks();\n\n'
      '  @override\n'
      '  Future<void> initialize() async => listenToTicks();\n'
      '}\n\n';
  static const String _upload = '  Future<void> uploadTasks() async => countTasks();\n';
  static const String _count = '  /// The tasks.\n  int countTasks() => 0;\n';
  static const String _listen = '  void listenToTicks() => <int>[].forEach(onTick);\n';
  static const String _onTick = '  void onTick(int tick) {}\n';
  static const String _unused = '  void forget() {}\n';

  @override
  void setUp() {
    rule = ServiceExtensionMemberOrder();
    super.setUp();
  }

  /// The file whose extension declares [helpers], each separated by a blank
  /// line.
  static String _fileOf(List<String> helpers) =>
      '${ServicesRuleTest.import}$_class'
      'extension on SyncServiceImpl {\n'
      '${helpers.join('\n')}'
      '}\n';

  Future<void> test_inTheOrderOfTheFirstCall() async {
    // Arrange
    final code = _fileOf(<String>[_upload, _count, _listen, _onTick, _unused]);

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_helperAboveTheOneThatCallsIt() async {
    // Arrange
    final code = _fileOf(<String>[_count, _upload, _listen, _onTick, _unused]);

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^uploadTasks^() async']);
  }

  Future<void> test_handlerAboveItsListenTo() async {
    // Arrange
    final code = _fileOf(<String>[_upload, _count, _onTick, _listen, _unused]);

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^listenToTicks^() =>']);
  }

  Future<void> test_helperTheClassNeverCallsAboveACalledOne() async {
    // Arrange
    final code = _fileOf(<String>[_unused, _upload, _count, _listen, _onTick]);

    // Act
    final unit = await resolve(file: _file, code: code);

    // Assert
    expect(
      unit.diagnostics
          .where((diagnostic) => diagnostic.diagnosticCode.type.name == 'LINT')
          .map((diagnostic) => diagnostic.message),
      <String>[
        "'uploadTasks' comes above 'forget', which 'SyncServiceImpl' never calls.",
        "'countTasks' comes above 'forget', which 'SyncServiceImpl' never calls.",
        "'listenToTicks' comes above 'forget', which 'SyncServiceImpl' never calls.",
        "'onTick' comes above 'forget', which 'SyncServiceImpl' never calls.",
      ],
    );
  }

  Future<void> test_messageSaysWhichIsCalledFirst() async {
    // Arrange
    final code = _fileOf(<String>[_listen, _onTick, _upload, _count, _unused]);

    // Act
    final unit = await resolve(file: _file, code: code);

    // Assert
    expect(
      unit.diagnostics
          .where((diagnostic) => diagnostic.diagnosticCode.type.name == 'LINT')
          .map((diagnostic) => diagnostic.message),
      <String>[
        "'uploadTasks' comes above 'listenToTicks', since 'SyncServiceImpl' calls it first.",
        "'countTasks' comes above 'listenToTicks', since 'SyncServiceImpl' calls it first.",
      ],
    );
  }

  Future<void> test_fixOrdersTheExtension() async {
    // Arrange
    final unit = await resolve(file: _file, code: _fileOf(<String>[_unused, _onTick, _count, _listen, _upload]));

    // Act
    final fixed = await FixRunner(unit).fix(OrderServiceExtensionMembers.new);

    // Assert
    expect(fixed, _fileOf(<String>[_upload, _count, _listen, _onTick, _unused]));
  }
}
