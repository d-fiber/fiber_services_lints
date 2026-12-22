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

import 'package:fiber_services_lints/src/fixes/analytics/use_analytika_writer.dart';
import 'package:fiber_services_lints/src/rules/analytics/typed_analytics_only.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(TypedAnalyticsOnlyTest);
  });
}

@reflectiveTest
final class TypedAnalyticsOnlyTest extends ServicesRuleTest {
  static const String _file = 'src/payments/payment_service.dart';

  static const String _analytika = '''
final class InteractionBook {
  const InteractionBook();

  void errorShown(String error) {}
}

final class EventBook {
  const EventBook();

  int get count => 0;
}

abstract final class Analytika {
  static const InteractionBook interactions = InteractionBook();

  static const EventBook events = EventBook();

  static Future<void> initialize() async {}
}

final class AnalytikaWriter {
  const AnalytikaWriter();

  void errorShown(String error) {}
}
''';

  @override
  String get serviceImpl =>
      "import 'package:fiber_services_analytika/fiber_services_analytika.dart';\n\n"
      'abstract base class ServiceImpl {\n'
      '  const ServiceImpl();\n\n'
      '  AnalytikaWriter get analytika => const AnalytikaWriter();\n'
      '}\n';

  @override
  void setUp() {
    newPackage('fiber_services_analytika').addFile('lib/fiber_services_analytika.dart', _analytika);
    rule = TypedAnalyticsOnly();
    super.setUp();
  }

  /// A payment service whose `pay` does [body].
  static String _serviceOf(String body) =>
      "${ServicesRuleTest.import}import 'package:fiber_services_analytika/fiber_services_analytika.dart';\n\n"
      'abstract interface class PaymentService {\n'
      '  void pay();\n'
      '}\n\n'
      '@Service()\n'
      'final class PaymentServiceImpl extends ServiceImpl implements PaymentService {\n'
      '  @override\n'
      '  void pay() {\n'
      '    $body\n'
      '  }\n'
      '}\n';

  Future<void> test_theWriterOfTheService() async {
    // Arrange
    final code = _serviceOf("analytika.errorShown('refused');")
        .replaceFirst("import 'package:fiber_services_analytika/fiber_services_analytika.dart';\n\n", '');

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_theFacadeInAService() async {
    // Arrange
    final code = _serviceOf("Analytika.interactions.errorShown('refused');\n    Analytika.events.count;");

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['Analytika.interactions', 'Analytika.events']);
  }

  Future<void> test_theFacadeOutsideSrc() async {
    // Arrange
    const code =
        "import 'package:fiber_services_analytika/fiber_services_analytika.dart';\n\n"
        'Future<void> start() => Analytika.initialize();\n';

    // Assert
    await assertInFile(file: 'init.dart', code: code);
  }

  Future<void> test_fixGoesThroughTheWriter() async {
    // Arrange
    final unit = await resolve(file: _file, code: _serviceOf("Analytika.interactions.errorShown('refused');"));

    // Act
    final fixed = await FixRunner(unit).fix(UseAnalytikaWriter.new);

    // Assert
    expect(fixed, _serviceOf("analytika.errorShown('refused');"));
  }
}
