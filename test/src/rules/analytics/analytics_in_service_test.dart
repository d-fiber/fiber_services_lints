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

import 'package:fiber_services_lints/src/rules/analytics/analytics_in_service.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(AnalyticsInServiceTest);
  });
}

@reflectiveTest
final class AnalyticsInServiceTest extends ServicesRuleTest {
  static const String _group = '''
@Analytics(tag: 'payment')
abstract final class PaymentAnalytics {}
''';

  static const String _service = '''
abstract interface class PaymentService {}

@Service()
final class PaymentServiceImpl extends ServiceImpl implements PaymentService {}
''';

  @override
  void setUp() {
    rule = AnalyticsInService();
    super.setUp();
  }

  Future<void> test_groupInTheFileOfItsService() async {
    // Arrange
    const code = '${ServicesRuleTest.import}$_group\n$_service';

    // Assert
    await assertInFile(file: 'src/payments/payment_service.dart', code: code);
  }

  Future<void> test_groupInAFileWithoutService() async {
    // Arrange
    const code = '${ServicesRuleTest.import}$_group';

    // Assert
    await assertInFile(file: 'src/payments/payment_analytics.dart', code: code, at: <String>['PaymentAnalytics']);
  }

  Future<void> test_secondGroupOfAServiceFile() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}$_group\n'
        "@Analytics(tag: 'cart')\n"
        'abstract final class CartAnalytics {}\n\n'
        '$_service';

    // Assert
    await assertInFile(file: 'src/payments/payment_service.dart', code: code, at: <String>['CartAnalytics']);
  }
}
