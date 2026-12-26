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

import 'package:fiber_services_lints/src/fixes/logs/declare_typed_log_message.dart';
import 'package:fiber_services_lints/src/rules/logs/typed_log_messages_only.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() => defineReflectiveSuite(() => defineReflectiveTests(TypedLogMessagesOnlyTest));

@reflectiveTest
final class TypedLogMessagesOnlyTest extends ServicesRuleTest {
  static const String _file = 'src/payments/payment_service.dart';
  static const String _imports =
      "import 'package:fiber_log/fiber_log.dart';\n"
      "import 'package:fiber_services/fiber_services.dart';\n"
      '\n';
  static const String _contract = 'abstract interface class PaymentService {\n  void pay(int amountCents);\n}\n';
  static const String _group =
      "@Log(tag: 'payment')\n"
      'abstract final class PaymentLogs {\n'
      "  @InfoLog('Paid.')\n"
      '  void paid();\n'
      '}\n'
      '\n';

  @override
  String get serviceImpl => '''
import 'dart:async';

import 'package:fiber_log/fiber_log.dart';

abstract base class ServiceImpl {
  const ServiceImpl();

  LogWriter get log => const LogWriter();

  Future<void> initialize() async {}

}
''';

  @override
  void setUp() {
    rule = TypedLogMessagesOnly();
    super.setUp();
  }

  /// The file of a service whose `pay` runs [body], below [above].
  static String _fileOf({required String body, String above = ''}) =>
      '$_imports'
      '$above'
      '$_contract'
      '\n'
      '@Service()\n'
      'final class PaymentServiceImpl extends ServiceImpl implements PaymentService {\n'
      '  final List<int> _lines = <int>[];\n'
      '\n'
      '  @override\n'
      '  void pay(int amountCents) {\n'
      '$body'
      '  }\n'
      '}\n';

  Future<void> test_typedMessage() async {
    // Arrange
    final code = _fileOf(
      body: '    print(log);\n',
      above: _group,
    ).replaceFirst("import 'package:fiber_log/fiber_log.dart';\n", '');

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_freeTextOfTheWriterAndOfLog() async {
    // Arrange
    final code = _fileOf(body: "    log.info(message: 'Paying.');\n    Logan.info(message: 'Paid.');\n");

    // Assert
    await assertInFile(
      file: _file,
      code: code,
      at: <String>["^log.info(message: 'Paying.')^", "^Logan.info(message: 'Paid.')^"],
    );
  }

  Future<void> test_freeTextOutsideSrc() async {
    // Arrange
    const code = "import 'package:fiber_log/fiber_log.dart';\n\nvoid report() => Logan.info(message: 'Paid.');\n";

    // Assert
    await assertInFile(file: 'models/payments/report.dart', code: code);
  }

  Future<void> test_fixAddsToTheGroup() async {
    // Arrange
    final code = _fileOf(
      body:
          r"    log.info(message: 'Paying $amountCents cents for ${_lines.length} lines.', tag: 'pay');"
          '\n',
      above: _group,
    );
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(DeclareTypedLogMessage.new);

    // Assert
    expect(
      fixed,
      contains(
        "  void paid();\n\n  @InfoLog('Paying {amountCents} cents for {lineCount} lines.')\n"
        '  void paying({required int amountCents, required int lineCount});\n}\n',
      ),
    );
    expect(fixed, contains('    log.payment.paying(amountCents: amountCents, lineCount: _lines.length);\n'));
  }

  Future<void> test_fixCreatesTheGroupAndItsPart() async {
    // Arrange
    final code = _fileOf(
      body: "    Logan.info(message: 'Paid.');\n    log.error(message: 'Paid.', error: amountCents);\n",
    );
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(DeclareTypedLogMessage.new);

    // Assert
    expect(
      fixed,
      startsWith(
        "${_imports.trimRight()}\n\npart '../../gen/log/payments/payment_service.g.dart';\n\n"
        "@Log(tag: 'payment')\n"
        'abstract final class PaymentLogs {\n'
        "  @InfoLog('Paid.')\n"
        '  void paid();\n'
        '}\n'
        '\n'
        'abstract interface class PaymentService {',
      ),
    );
    expect(fixed, contains('    log.payment.paid();\n'));
  }

  Future<void> test_fixKeepsTheErrorAndNamesWithTheNextWord() async {
    // Arrange
    final code = _fileOf(
      body:
          r"    log.error(message: 'Paid $amountCents twice.', error: amountCents);"
          '\n',
      above: _group,
    );
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(DeclareTypedLogMessage.new);

    // Assert
    expect(fixed, contains("  @ErrorLog('Paid {amountCents} twice.')\n"));
    expect(fixed, contains('  void paidTwice({required int amountCents, Object? error});\n'));
    expect(fixed, contains('    log.payment.paidTwice(amountCents: amountCents, error: amountCents);\n'));
  }

  Future<void> test_noFixForData() async {
    // Arrange
    final code = _fileOf(body: "    log.info(message: 'Paid.', data: <String, Object?>{});\n", above: _group);
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(DeclareTypedLogMessage.new);

    // Assert
    expect(fixed, code);
  }

  Future<void> test_fixTakesAListOfLoggableValues() async {
    // Arrange
    final code = _fileOf(
      body:
          r"    log.info(message: 'Paid $_lines${_lines.first}.');"
          '\n',
      above: _group,
    );
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(DeclareTypedLogMessage.new);

    // Assert
    expect(fixed, contains('required List<int> lines, required int first'));
  }

  Future<void> test_fixGivesAnotherValueAsText() async {
    // Arrange
    final code = _fileOf(
      body:
          r"    log.info(message: 'The cart ${_lines.toSet()} paid ${_lines.isEmpty ? null : Object()}.');"
          '\n',
      above: _group,
    );
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(DeclareTypedLogMessage.new);

    // Assert
    expect(
      fixed,
      contains(
        "  @InfoLog('The cart {lines} paid {value}.')\n  void cart({required String lines, required String? value});\n",
      ),
    );
    expect(
      fixed,
      contains(
        'log.payment.cart(lines: (_lines.toSet()).toString(), value: (_lines.isEmpty ? null : Object())?.toString())',
      ),
    );
  }

  Future<void> test_fixNamesTheMessageAfterItsFirstWords() async {
    // Arrange
    final code = _fileOf(
      body:
          r"    log.info(message: 'Payment cancelled for $amountCents cents.');"
          '\n',
      above: _group,
    );
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(DeclareTypedLogMessage.new);

    // Assert
    expect(fixed, contains('  void paymentCancelled({required int amountCents});\n'));
  }

  Future<void> test_fixTakesTheEnumAndRemovesTheUnusedTag() async {
    // Arrange
    final code = _fileOf(
      body:
          '    final reason = Reason.late;\n'
          r"    log.info(message: 'Refused: ${reason.name}.', tag: _payTag);"
          '\n',
      above: "const String _payTag = 'pay';\n\nenum Reason { late }\n\n$_group",
    );
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(DeclareTypedLogMessage.new);

    // Assert
    expect(fixed, contains("  @InfoLog('Refused: {reason}.')\n  void refused({required Reason reason});\n"));
    expect(fixed, contains('    log.payment.refused(reason: reason);\n'));
    expect(fixed, isNot(contains('_payTag')));
  }
}
