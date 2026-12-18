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

import 'package:fiber_services_lints/src/rules/flow/service_override_single_guard.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ServiceOverrideSingleGuardTest);
  });
}

@reflectiveTest
final class ServiceOverrideSingleGuardTest extends ServicesRuleTest {
  static const String _file = 'src/polls/poll_service.dart';

  @override
  void setUp() {
    rule = ServiceOverrideSingleGuard();
    super.setUp();
  }

  static String _fileOf(String body) =>
      '${ServicesRuleTest.import}'
      'abstract interface class PollService {\n'
      '  void vote(int pollId);\n'
      '}\n'
      '\n'
      '@Service()\n'
      'final class PollServiceImpl extends ServiceImpl implements PollService {\n'
      '  @override\n'
      '  void vote(int pollId) {\n'
      '$body'
      '    record(pollId);\n'
      '  }\n'
      '}\n'
      '\n'
      'extension on PollServiceImpl {\n'
      '  bool hasVoted(int pollId) => false;\n'
      '\n'
      '  bool isClosed(int pollId) => false;\n'
      '\n'
      '  void record(int pollId) {}\n'
      '}\n';

  Future<void> test_oneGuard() async {
    // Arrange
    final code = _fileOf('    if (hasVoted(pollId)) return;\n');

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_twoGuards() async {
    // Arrange
    final code = _fileOf(
      '    if (hasVoted(pollId)) return;\n    if (isClosed(pollId)) {\n      throw Exception(\'closed\');\n    }\n',
    );

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^if^ (isClosed']);
  }

  Future<void> test_anIfWithElseIsNotAGuard() async {
    // Arrange
    final code = _fileOf(
      '    if (hasVoted(pollId)) return;\n'
      '    if (isClosed(pollId)) {\n'
      '      return;\n'
      '    } else {\n'
      '      print(1);\n'
      '    }\n',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_guardsOfTheExtensionAreLeftAlone() async {
    // Arrange
    final code =
        '${ServicesRuleTest.import}'
        'abstract interface class PollService {}\n'
        '\n'
        '@Service()\n'
        'final class PollServiceImpl extends ServiceImpl implements PollService {}\n'
        '\n'
        'extension on PollServiceImpl {\n'
        '  void record(int pollId) {\n'
        '    if (pollId < 0) return;\n'
        '    if (pollId > 9) return;\n'
        '  }\n'
        '}\n';

    // Assert
    await assertInFile(file: _file, code: code);
  }
}
