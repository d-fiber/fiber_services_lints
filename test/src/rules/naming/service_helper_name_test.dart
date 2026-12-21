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

import 'package:fiber_services_lints/src/fixes/naming/rename_service_helper.dart';
import 'package:fiber_services_lints/src/rules/naming/service_helper_name.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/event_service_file.dart';
import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ServiceHelperNameTest);
  });
}

@reflectiveTest
final class ServiceHelperNameTest extends ServicesRuleTest {
  static const String _file = 'src/sync/sync_service.dart';

  static String _service({required String call, required String helper, String fields = ''}) =>
      '${ServicesRuleTest.import}'
      "final PreferenceBoolean _isAllowed = PreferenceBoolean(key: 'is_allowed');\n"
      '\n'
      'abstract interface class Ticker {\n'
      '  void cancel();\n'
      '}\n'
      '\n'
      'abstract interface class SyncService {\n'
      '  void run(bool isOn);\n'
      '}\n'
      '\n'
      '@Service()\n'
      'final class SyncServiceImpl extends ServiceImpl implements SyncService {\n'
      '  final ObservableBoolean _isOn = ObservableBoolean();\n'
      '$fields'
      '\n'
      '  @override\n'
      '  void run(bool isOn) => $call;\n'
      '}\n'
      '\n'
      'extension on SyncServiceImpl {\n'
      '$helper\n'
      '}\n';

  @override
  void setUp() {
    rule = ServiceHelperName();
    super.setUp();
  }

  Future<void> test_canonicalNames() async {
    // Arrange
    final code = _service(
      call: 'setIsOn(isOn)',
      fields: '  Ticker? _syncTimer;\n',
      helper:
          '  void setIsOn(bool isOn) => _isOn.value = isOn;\n'
          '\n'
          '  Future<bool> saveIsAllowed(bool isAllowed) => _isAllowed.set(isAllowed);\n'
          '\n'
          '  Future<void> closeIsOn() => _isOn.close();\n'
          '\n'
          '  void cancelSyncTimer() {\n'
          '    _syncTimer?.cancel();\n'
          '    _syncTimer = null;\n'
          '  }',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_preferenceSetIsSaved() async {
    // Arrange
    final code = _service(
      call: 'setIsAllowed(isOn)',
      helper: '  Future<bool> setIsAllowed(bool isAllowed) => _isAllowed.set(isAllowed);',
    );

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['Future<bool> ^setIsAllowed^']);
  }

  Future<void> test_observableSet() async {
    // Arrange
    final code = _service(call: 'turn(isOn)', helper: '  void turn(bool isOn) => _isOn.value = isOn;');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['void ^turn^']);
  }

  Future<void> test_observableSetWithItsParameter() async {
    // Arrange
    final code = _service(call: 'turn(isOn)', helper: '  void turn(bool isOn) => _isOn.set(isOn);');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['void ^turn^']);
  }

  Future<void> test_observableSetWithItsParameterNamedSet() async {
    // Arrange
    final code = _service(call: 'setIsOn(isOn)', helper: '  void setIsOn(bool isOn) => _isOn.set(isOn);');

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_observableSetOfALiteralIsFree() async {
    // Arrange
    final code = _service(
      call: 'markOn()',
      helper: '  void markOn() => _isOn.set(true);\n\n  void markOff() => _isOn.set(false);',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_close() async {
    // Arrange
    final code = _service(
      call: 'turnOff()',
      helper: '  void turnOff() => _isOn.value = false;\n\n  Future<void> end() => _isOn.close();',
    );

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['Future<void> ^end^']);
  }

  Future<void> test_helperToInlineIsNotNamed() async {
    // Arrange
    final code = _service(
      call: 'stopAll()',
      helper: '  void stopAll() {\n    end();\n  }\n\n  Future<void> end() => _isOn.close();',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_timer() async {
    // Arrange
    final code = _service(
      call: 'stop()',
      fields: '  Ticker? _syncTimer;\n',
      helper: '  void stop() {\n    _syncTimer?.cancel();\n    _syncTimer = null;\n  }',
    );

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['void ^stop^']);
  }

  Future<void> test_otherBodyIsFree() async {
    // Arrange
    final code = _service(call: 'markOn()', helper: '  void markOn() => _isOn.value = true;');

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_takenNameIsKept() async {
    // Arrange
    final code = _service(
      call: 'turn(isOn)',
      helper: '  void turn(bool isOn) => _isOn.value = isOn;\n\n  void setIsOn() => _isOn.value = true;',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_message() async {
    // Arrange
    final unit = await resolve(
      file: _file,
      code: _service(
        call: 'setIsAllowed(isOn)',
        helper: '  Future<bool> setIsAllowed(bool isAllowed) => _isAllowed.set(isAllowed);',
      ),
    );

    // Act
    final message = unit.diagnostics
        .where((diagnostic) => diagnostic.diagnosticCode == ServiceHelperName.code)
        .single
        .message;

    // Assert
    expect(
      message,
      "'setIsAllowed' only saves the preference '_isAllowed': a helper with this one instruction is named "
      "'saveIsAllowed'.",
    );
  }

  Future<void> test_fixRenamesTheHelperAndItsCalls() async {
    // Arrange
    final unit = await resolve(
      file: _file,
      code: _service(
        call: 'setIsAllowed(isOn)',
        helper: '  Future<bool> setIsAllowed(bool isAllowed) => _isAllowed.set(isAllowed);',
      ),
    );

    // Act
    final fixed = await FixRunner(unit).fix(RenameServiceHelper.new);

    // Assert
    expect(
      fixed,
      _service(
        call: 'saveIsAllowed(isOn)',
        helper: '  Future<bool> saveIsAllowed(bool isAllowed) => _isAllowed.set(isAllowed);',
      ),
    );
  }

  Future<void> test_sendOfAnEvent() async {
    // Arrange
    EventServiceFile.writeGenerated(this);
    final code = EventServiceFile.emitter(
      contract: '  void pay(String orderId);\n',
      members: '  @override\n  void pay(String orderId) => notify(orderId);\n',
      extension: '  void notify(String orderId) => events.payments.paymentSucceeded.send(PaymentSucceeded(orderId: orderId));\n',
    );

    // Assert
    await assertInFile(file: EventServiceFile.path, code: code, at: <String>['void ^notify^(']);
  }

  Future<void> test_sendOfAnEventNamedAfterIt() async {
    // Arrange
    EventServiceFile.writeGenerated(this);
    final code = EventServiceFile.emitter(
      contract: '  void pay(String orderId);\n',
      members: '  @override\n  void pay(String orderId) => sendPaymentSucceeded(orderId);\n',
      extension:
          '  void sendPaymentSucceeded(String orderId) =>\n'
          '      events.payments.paymentSucceeded.send(PaymentSucceeded(orderId: orderId));\n',
    );

    // Assert
    await assertInFile(file: EventServiceFile.path, code: code);
  }
}
