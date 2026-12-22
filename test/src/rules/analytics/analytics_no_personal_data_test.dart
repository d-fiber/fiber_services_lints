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

import 'package:fiber_services_lints/src/rules/analytics/analytics_no_personal_data.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(AnalyticsNoPersonalDataTest);
  });
}

@reflectiveTest
final class AnalyticsNoPersonalDataTest extends ServicesRuleTest {
  static const String _file = 'src/polls/poll_service.dart';

  static const String _types = '''
extension type const PollKey(String value) {}

@Json()
final class Cost {
  final int minorUnits;
  final String currencyCode;

  const Cost({required this.minorUnits, required this.currencyCode});
}

@Json()
final class Voter {
  final int userAge;

  const Voter({required this.userAge});
}
''';

  @override
  void setUp() {
    rule = AnalyticsNoPersonalData();
    super.setUp();
  }

  /// A group of one event that takes [parameters].
  static String _groupOf(String parameters) =>
      '${ServicesRuleTest.import}$_types\n'
      "@Analytics(tag: 'poll')\n"
      'abstract final class PollAnalytics {\n'
      '  @Track()\n'
      '  void voted({$parameters});\n'
      '}\n';

  Future<void> test_countsChoicesAndFlags() async {
    // Arrange
    final code = _groupOf('required int commentLength, required bool isAnonymous, required int paidCount');

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_textAndItsExtensionType() async {
    // Arrange
    final code = _groupOf('required String comment, required PollKey key');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['comment', '^key^}']);
  }

  Future<void> test_namesOfPersonalData() async {
    // Arrange
    final code = _groupOf('required int pollId, required int userAge, required int cardNumber');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['pollId', 'int ^userAge^,', 'cardNumber']);
  }

  Future<void> test_modelThatHoldsATextOrAPersonalField() async {
    // Arrange
    final code = _groupOf('required Cost cost, required Voter voter');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^cost^,', '^voter^}']);
  }
}
