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

import 'package:fiber_services_lints/src/fixes/lifecycle/keep_thirty_days.dart';
import 'package:fiber_services_lints/src/rules/lifecycle/retention_at_most_thirty_days.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(RetentionAtMostThirtyDaysTest);
  });
}

@reflectiveTest
final class RetentionAtMostThirtyDaysTest extends ServicesRuleTest {
  static const String _file = 'init.dart';

  static const String _logOptions = '''
final class LogOptions {
  final Duration keepFor;

  const LogOptions({this.keepFor = const Duration(days: 30)});
}

abstract final class Logan {
  static Future<void> initialize({Duration keepFor = const Duration(days: 30)}) async {}
}
''';

  static const String _analytika = '''
final class AnalytikaOptions {
  final int retentionDays;

  const AnalytikaOptions({this.retentionDays = 30});
}

abstract final class Analytika {
  static Future<void> initialize({int retentionDays = 30, Object? sender}) async {}
}
''';

  static const Map<String, String> _libraries = <String, String>{
    'Log': 'package:fiber_log/src/log_options.dart',
    'Analytika': 'package:fiber_services_analytika/fiber_services_analytika.dart',
    'ChronoOptions': 'package:fiber_chrono/fiber_chrono.dart',
    'BlackboxOptions': 'package:fiber_blackbox/fiber_blackbox.dart',
  };

  /// The imports of the classes [code] names, then [code].
  static String _withImports(String code) {
    final imports = <String>[
      for (final MapEntry(key: name, value: library) in _libraries.entries)
        if (code.contains(name)) "import '$library';\n",
    ];
    return '${imports.join()}\n$code';
  }

  static String _codeOf(String body) => _withImports('Future<void> start() async {\n  $body\n}\n');

  @override
  void setUp() {
    rule = RetentionAtMostThirtyDays();
    newPackage('fiber_services_analytika').addFile('lib/fiber_services_analytika.dart', _analytika);
    newPackage('fiber_chrono').addFile(
      'lib/fiber_chrono.dart',
      'final class ChronoOptions {\n  final Duration keepFor;\n\n'
          '  const ChronoOptions({this.keepFor = const Duration(days: 30)});\n}\n',
    );
    newPackage('fiber_blackbox').addFile(
      'lib/fiber_blackbox.dart',
      'final class BlackboxOptions {\n  final Duration keepFor;\n\n'
          '  const BlackboxOptions({this.keepFor = const Duration(days: 30)});\n}\n',
    );
    newPackage('other_log').addFile(
      'lib/other_log.dart',
      'final class LogOptions {\n  final Duration keepFor;\n\n  const LogOptions({required this.keepFor});\n}\n',
    );
    super.setUp();
    newFile('/package/fiber_log/lib/src/log_options.dart', _logOptions);
  }

  Future<void> test_thirtyDaysOrLess() async {
    // Arrange
    final code = _codeOf(
      'const LogOptions(keepFor: Duration(days: 30));\n'
      '  const AnalytikaOptions(retentionDays: 7);\n'
      '  await Analytika.initialize(retentionDays: 30);\n'
      '  const ChronoOptions(keepFor: Duration(hours: 720));\n'
      '  const BlackboxOptions(keepFor: Duration(days: 3));',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_logOptions() async {
    // Assert
    await assertInFile(
      file: _file,
      code: _codeOf('const LogOptions(keepFor: Duration(days: 31));'),
      at: <String>['keepFor: Duration(days: 31)'],
    );
  }

  Future<void> test_loganInitialize() async {
    // Assert
    await assertInFile(
      file: _file,
      code: _codeOf('await Logan.initialize(keepFor: const Duration(days: 365));'),
      at: <String>['keepFor: const Duration(days: 365)'],
    );
  }

  Future<void> test_durationInHours() async {
    // Assert
    await assertInFile(
      file: _file,
      code: _codeOf('const LogOptions(keepFor: Duration(days: 30, hours: 1));'),
      at: <String>['keepFor: Duration(days: 30, hours: 1)'],
    );
  }

  Future<void> test_analytikaOptions() async {
    // Assert
    await assertInFile(
      file: _file,
      code: _codeOf('const AnalytikaOptions(retentionDays: 90);'),
      at: <String>['retentionDays: 90'],
    );
  }

  Future<void> test_analytikaInitialize() async {
    // Assert
    await assertInFile(
      file: _file,
      code: _codeOf('await Analytika.initialize(retentionDays: 90);'),
      at: <String>['retentionDays: 90'],
    );
  }

  Future<void> test_chronoAndBlackbox() async {
    // Arrange
    final code = _codeOf(
      'const ChronoOptions(keepFor: Duration(days: 60));\n'
      '  const BlackboxOptions(keepFor: Duration(days: 45));',
    );

    // Assert
    await assertInFile(
      file: _file,
      code: code,
      at: <String>['keepFor: Duration(days: 60)', 'keepFor: Duration(days: 45)'],
    );
  }

  Future<void> test_constantReference() async {
    // Arrange
    final code = _withImports(
      'const int _days = 60;\n\nconst AnalytikaOptions options = AnalytikaOptions(retentionDays: _days);\n',
    );

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['retentionDays: _days']);
  }

  Future<void> test_valueKnownAtRunTime() async {
    // Arrange
    final code = _withImports('AnalytikaOptions optionsFor(int days) => AnalytikaOptions(retentionDays: days);\n');

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_otherPackage() async {
    // Arrange
    final code =
        "import 'package:other_log/other_log.dart';\n\n"
        'const LogOptions options = LogOptions(keepFor: Duration(days: 90));\n';

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_messageSaysWhy() async {
    // Arrange
    final unit = await resolve(file: _file, code: _codeOf('await Analytika.initialize(retentionDays: 90);'));

    // Act
    final diagnostic = unit.diagnostics.single;

    // Assert
    expect(
      diagnostic.message,
      "'retentionDays' of 'Analytika.initialize' keeps the data longer than 30 days: data kept on the device is cut "
      'down to 30 days when the app runs.',
    );
    expect(diagnostic.correctionMessage, contains("'30'"));
  }

  Future<void> test_fixRemovesTheArgument() async {
    // Arrange
    final unit = await resolve(
      file: _file,
      code: _codeOf("await Analytika.initialize(retentionDays: 90, sender: 'backend');"),
    );

    // Act
    final fixed = await FixRunner(unit).fix(KeepThirtyDays.new);

    // Assert
    expect(fixed, _codeOf("await Analytika.initialize(sender: 'backend');"));
  }

  Future<void> test_fixRemovesTheLastArgument() async {
    // Arrange
    final unit = await resolve(
      file: _file,
      code: _codeOf("await Analytika.initialize(sender: 'backend', retentionDays: 90);"),
    );

    // Act
    final fixed = await FixRunner(unit).fix(KeepThirtyDays.new);

    // Assert
    expect(fixed, _codeOf("await Analytika.initialize(sender: 'backend');"));
  }
}
