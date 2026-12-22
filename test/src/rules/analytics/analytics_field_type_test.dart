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

import 'package:fiber_services_lints/src/rules/analytics/analytics_field_type.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(AnalyticsFieldTypeTest);
  });
}

@reflectiveTest
final class AnalyticsFieldTypeTest extends ServicesRuleTest {
  static const String _file = 'src/payments/payment_service.dart';

  static const String _types = '''
enum PaymentMethod { card, cash }

extension type const Cents(int value) {}

extension type const Method(PaymentMethod value) {}

@Json()
final class Cost {
  final int minorUnits;
  final bool isRefund;

  const Cost({required this.minorUnits, required this.isRefund});
}

@Json()
final class Basket {
  final List<int> items;

  const Basket({required this.items});
}
''';

  @override
  void setUp() {
    rule = AnalyticsFieldType();
    super.setUp();
  }

  /// A group of one event that takes [parameters].
  static String _groupOf(String parameters) =>
      '${ServicesRuleTest.import}$_types\n'
      "@Analytics(tag: 'payment')\n"
      'abstract final class PaymentAnalytics {\n'
      '  @Track()\n'
      '  void succeeded({$parameters});\n'
      '}\n';

  Future<void> test_acceptedTypes() async {
    // Arrange
    final code = _groupOf(
      'required int count, required double rate, num? total, required bool isFirst, '
      'required PaymentMethod method, required Cents amount, Cost? cost',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_durationAndList() async {
    // Arrange
    final code = _groupOf('required Duration openFor, required List<int> steps');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['openFor', 'steps']);
  }

  Future<void> test_extensionTypeOverAnEnum() async {
    // Arrange
    final code = _groupOf('required Method kind');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['kind']);
  }

  Future<void> test_modelThatHoldsAList() async {
    // Arrange
    final code = _groupOf('required Basket basket');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^basket^}']);
  }

  Future<void> test_stringIsLeftToThePersonalDataRule() async {
    // Arrange
    final code = _groupOf('required String note');

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_methodWithoutTrack() async {
    // Arrange
    final code = _groupOf('required int count').replaceFirst('  @Track()\n', '');

    // Assert
    await assertInFile(file: _file, code: code);
  }
}
