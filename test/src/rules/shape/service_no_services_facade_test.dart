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

import 'package:fiber_services_lints/src/rules/shape/service_no_services_facade.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ServiceNoServicesFacadeTest);
  });
}

@reflectiveTest
final class ServiceNoServicesFacadeTest extends ServicesRuleTest {
  static const String _file = 'src/cart/cart_service.dart';

  static const String _imports =
      "import 'package:fiber_services/fiber_services.dart';\n\n"
      "import '../../gen/services.g.dart';\n"
      "import '../payments/payment_service.dart';\n\n";

  static const String _contract = 'abstract interface class CartService {\n  Future<void> pay();\n}\n\n';

  @override
  void setUp() {
    rule = ServiceNoServicesFacade();
    super.setUp();
    write(
      file: 'src/payments/payment_service.dart',
      code:
          '${ServicesRuleTest.import}'
          'abstract interface class PaymentService {\n  Future<void> charge(int total);\n}\n\n'
          '@Service()\n'
          'final class PaymentServiceImpl extends ServiceImpl implements PaymentService {\n'
          '  @override\n  Future<void> charge(int total) async {}\n'
          '}\n',
    );
    write(
      file: 'gen/services.g.dart',
      code:
          "import '../src/payments/payment_service.dart';\n\n"
          'abstract final class Services {\n'
          '  static Future<void> initialize() async {}\n\n'
          '  static const PaymentsServices payments = PaymentsServices._();\n'
          '}\n\n'
          'final class PaymentsServices {\n'
          '  const PaymentsServices._();\n\n'
          '  PaymentService get payment => PaymentServiceImpl();\n'
          '}\n',
    );
  }

  /// The file of `CartServiceImpl`, whose `pay` is [pay], followed by
  /// [more].
  static String _fileOf({required String pay, String more = ''}) =>
      '$_imports$_contract'
      '@Service()\n'
      'final class CartServiceImpl extends ServiceImpl implements CartService {\n'
      '  final PaymentService _payment;\n\n'
      '  CartServiceImpl(this._payment);\n\n'
      '  @override\n'
      '  Future<void> pay() => $pay;\n'
      '}\n'
      '$more';

  Future<void> test_dependency() async {
    // Arrange
    final code = _fileOf(pay: '_payment.charge(1)').replaceFirst("import '../../gen/services.g.dart';\n", '');

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_serviceReadThroughServices() async {
    // Arrange
    final code = _fileOf(pay: 'Services.payments.payment.charge(_payment.hashCode)');

    // Act
    final unit = await resolve(file: _file, code: code);

    // Assert
    expect(
      unit.diagnostics
          .where((diagnostic) => diagnostic.diagnosticCode.type.name == 'LINT')
          .map((diagnostic) => diagnostic.message),
      <String>[
        "'Services.payments.payment' reads the services through the generated facade: receive the 'PaymentService' "
            'in the constructor.',
      ],
    );
  }

  Future<void> test_initializeCalled() async {
    // Arrange
    final code = _fileOf(pay: 'Services.initialize().then((value) => _payment.charge(1))');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^Services.initialize()^.then']);
  }

  Future<void> test_readStopsAtTheService() async {
    // Arrange
    final code = _fileOf(pay: 'Services.payments.payment.charge(1).then((value) => _payment.hashCode)');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^Services.payments.payment^.charge(1).then']);
  }

  Future<void> test_fileWithoutAServiceIsLeftAlone() async {
    // Arrange
    final code =
        "import '../../gen/services.g.dart';\n\n"
        'Future<void> start() => Services.initialize();\n';

    // Assert
    await assertInFile(file: 'src/app/start.dart', code: code);
  }

  Future<void> test_runOfAJobIsLeftAlone() async {
    // Arrange
    final code = _fileOf(
      pay: '_payment.charge(1)',
      more:
          '\n'
          "@Job('charge_cart')\n"
          'final class ChargeCart extends JobTask {\n'
          '  const ChargeCart();\n\n'
          '  @override\n'
          '  Future<JobOutcome> run(JobContext context) async {\n'
          '    await Services.payments.payment.charge(1);\n'
          '    return const JobOutcome.done();\n'
          '  }\n'
          '}\n',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_otherMethodOfAJob() async {
    // Arrange
    final code = _fileOf(
      pay: '_payment.charge(1)',
      more:
          '\n'
          "@Job('charge_cart')\n"
          'final class ChargeCart extends JobTask {\n'
          '  const ChargeCart();\n\n'
          '  Future<void> charge() => Services.payments.payment.charge(1);\n'
          '}\n',
    );

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['=> ^Services.payments.payment^.charge(1);\n}']);
  }

  Future<void> test_fileOutOfSrcIsLeftAlone() async {
    // Arrange
    final code = _fileOf(pay: 'Services.payments.payment.charge(_payment.hashCode)').replaceAll('../../', '../');

    // Assert
    await assertInFile(file: 'tools/cart_service.dart', code: code.replaceAll("'../payments/", "'../src/payments/"));
  }
}
