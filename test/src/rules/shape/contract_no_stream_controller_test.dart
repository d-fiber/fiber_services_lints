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

import 'package:fiber_services_lints/src/rules/shape/contract_no_stream_controller.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ContractNoStreamControllerTest);
  });
}

@reflectiveTest
final class ContractNoStreamControllerTest extends ServicesRuleTest {
  static const String _file = 'src/notifications/notification_service.dart';

  @override
  void setUp() {
    rule = ContractNoStreamController();
    super.setUp();
  }

  static String _fileOf(String members) =>
      "import 'dart:async';\n"
      '\n'
      '${ServicesRuleTest.import}'
      'abstract interface class NotificationService {\n'
      '$members'
      '}\n'
      '\n'
      '@Service()\n'
      'final class NotificationServiceImpl extends ServiceImpl implements NotificationService {\n'
      '  @override\n'
      '  dynamic noSuchMethod(Invocation invocation) => null;\n'
      '}\n';

  Future<void> test_aClassThatIsASink() async {
    // Arrange
    final code =
        '${_fileOf('  Controller<int> get notices;\n')}\nabstract class Controller<T> implements StreamSink<T> {}\n';

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['Controller<int>']);
  }

  Future<void> test_sinkParameter() async {
    // Arrange
    final code = _fileOf('  void pipe(StreamSink<int> sink);\n');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['StreamSink<int>']);
  }

  Future<void> test_stream() async {
    // Arrange
    final code = _fileOf('  Stream<int> get notices;\n');

    // Assert
    await assertInFile(file: _file, code: code);
  }
}
