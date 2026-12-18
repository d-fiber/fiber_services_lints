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

import 'package:fiber_services_lints/src/fixes/shape/end_doc_sentence.dart';
import 'package:fiber_services_lints/src/rules/shape/service_doc_sentence.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ServiceDocSentenceTest);
  });
}

@reflectiveTest
final class ServiceDocSentenceTest extends ServicesRuleTest {
  static const String _file = 'src/location/location_service.dart';

  @override
  void setUp() {
    rule = ServiceDocSentence();
    super.setUp();
  }

  static String _fileOf(String doc) =>
      '${ServicesRuleTest.import}'
      '/// The place of the user.\n'
      'abstract interface class LocationService {\n'
      '$doc'
      '  Observable<int> get reportedAt;\n'
      '}\n'
      '\n'
      '@Service()\n'
      'final class LocationServiceImpl extends ServiceImpl implements LocationService {\n'
      '  @override\n'
      '  dynamic noSuchMethod(Invocation invocation) => null;\n'
      '}\n';

  Future<void> test_endsWithAPeriod() async {
    // Arrange
    final code = _fileOf('  /// When the position was reported.\n');

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_noPeriod() async {
    // Arrange
    final code = _fileOf('  /// When the position was reported\n');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['/// When the position was reported']);
  }

  Future<void> test_lastLineIsRead() async {
    // Arrange
    final code = _fileOf('  /// When the position was reported.\n  ///\n  /// Null before the first one\n');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['/// Null before the first one']);
  }

  Future<void> test_colonBeforeCode() async {
    // Arrange
    final code = _fileOf(
      '  /// When the position was reported, as in:\n  ///\n  /// ```dart\n  /// final at = x\n  /// ```\n',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_closingBracketAfterThePeriod() async {
    // Arrange
    final code = _fileOf('  /// When the position was reported (in UTC.)\n');

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_fixAddsThePeriod() async {
    // Arrange
    final code = _fileOf('  /// When the position was reported  \n');
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(EndDocSentence.new);

    // Assert
    expect(fixed, contains('  /// When the position was reported.  \n'));
  }
}
