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

import 'package:fiber_services_lints/src/fixes/analytics/rename_analytics_group.dart';
import 'package:fiber_services_lints/src/rules/analytics/analytics_group_name.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(AnalyticsGroupNameTest);
  });
}

@reflectiveTest
final class AnalyticsGroupNameTest extends ServicesRuleTest {
  static const String _file = 'src/payments/payment_service.dart';

  static const String _service = '''
abstract interface class PaymentService {
  void pay();
}

@Service()
final class PaymentServiceImpl extends ServiceImpl implements PaymentService {
  @override
  void pay() => PaymentAnalytics.count;
}
''';

  @override
  void setUp() {
    rule = AnalyticsGroupName();
    super.setUp();
  }

  /// A file of `PaymentService` whose group is [name], with the tag [tag].
  static String _fileOf({required String name, required String tag}) =>
      "${ServicesRuleTest.import}@Analytics(tag: '$tag')\n"
      'abstract final class $name {\n'
      '  static const int count = 0;\n'
      '}\n\n'
      '${_service.replaceAll('PaymentAnalytics', name)}';

  Future<void> test_namedAfterItsService() async {
    // Arrange
    final code = _fileOf(name: 'PaymentAnalytics', tag: 'payment');

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_nameOfTwoWords() async {
    // Arrange
    final code = _fileOf(name: 'LaunchCounterAnalytics', tag: 'launch_counter').replaceAll('Payment', 'LaunchCounter');

    // Assert
    await assertInFile(file: 'src/launch/launch_counter_service.dart', code: code);
  }

  Future<void> test_fileWithoutService() async {
    // Arrange
    const code =
        "${ServicesRuleTest.import}@Analytics(tag: 'other')\n"
        'abstract final class OtherAnalytics {}\n';

    // Assert
    await assertInFile(file: 'src/payments/payment_analytics.dart', code: code);
  }

  Future<void> test_wrongName() async {
    // Arrange
    final code = _fileOf(name: 'ShopAnalytics', tag: 'payment');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['ShopAnalytics']);
  }

  Future<void> test_wrongTag() async {
    // Arrange
    final code = _fileOf(name: 'PaymentAnalytics', tag: 'checkout');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>["'checkout'"]);
  }

  Future<void> test_fixRenamesTheGroupAndItsTag() async {
    // Arrange
    final unit = await resolve(
      file: _file,
      code: _fileOf(name: 'ShopAnalytics', tag: 'checkout'),
    );

    // Act
    final fixed = await FixRunner(unit).fix(RenameAnalyticsGroup.new);

    // Assert
    expect(fixed, _fileOf(name: 'PaymentAnalytics', tag: 'payment'));
  }
}
