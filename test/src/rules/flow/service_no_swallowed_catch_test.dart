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

import 'package:fiber_services_lints/src/rules/flow/service_no_swallowed_catch.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ServiceNoSwallowedCatchTest);
  });
}

@reflectiveTest
final class ServiceNoSwallowedCatchTest extends ServicesRuleTest {
  static const String _file = 'src/payments/payment_service.dart';

  @override
  String get serviceImpl => '''
import 'dart:async';

import 'package:fiber_log/fiber_log.dart';

abstract class ServiceImpl {
  const ServiceImpl();

  LogWriter get log => const LogWriter();

  Future<void> init() async {}

  FutureOr<void> dispose() {}
}
''';

  @override
  void setUp() {
    rule = ServiceNoSwallowedCatch();
    super.setUp();
  }

  static String _fileOf(String catchBody) =>
      '${ServicesRuleTest.import}'
      'abstract interface class PaymentService {}\n'
      '\n'
      '@Service()\n'
      'final class PaymentServiceImpl extends ServiceImpl implements PaymentService {}\n'
      '\n'
      'extension on PaymentServiceImpl {\n'
      '  void send() {\n'
      '    try {\n'
      '      print(1);\n'
      '    } catch (error) {\n'
      '$catchBody'
      '    }\n'
      '  }\n'
      '}\n';

  Future<void> test_swallowed() async {
    // Arrange
    final code = _fileOf('      print(error);\n');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^catch^ (error)']);
  }

  Future<void> test_logged() async {
    // Arrange
    final code = _fileOf("      log.info(message: 'Failed.');\n");

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_rethrown() async {
    // Arrange
    final code = _fileOf('      rethrow;\n');

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_thrownAgain() async {
    // Arrange
    final code = _fileOf('      throw Exception(error.toString());\n');

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_onClause() async {
    // Arrange
    final code =
        '${ServicesRuleTest.import}'
        'abstract interface class PaymentService {}\n'
        '\n'
        '@Service()\n'
        'final class PaymentServiceImpl extends ServiceImpl implements PaymentService {\n'
        '  void send() {\n'
        '    try {\n'
        '      print(1);\n'
        '    } on Exception {\n'
        '      print(2);\n'
        '    }\n'
        '  }\n'
        '}\n';

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^on^ Exception']);
  }

  Future<void> test_outsideAService() async {
    // Arrange
    const code =
        'void send() {\n'
        '  try {\n'
        '    print(1);\n'
        '  } catch (error) {\n'
        '    print(error);\n'
        '  }\n'
        '}\n';

    // Assert
    await assertInFile(file: _file, code: code);
  }
}
