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

import 'package:fiber_services_lints/src/rules/jobs/background_job_access.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(BackgroundJobAccessTest);
  });
}

@reflectiveTest
final class BackgroundJobAccessTest extends ServicesRuleTest {
  static const String _file = 'src/hash/hash_service.dart';

  static String _taskOf({required String body, bool isBackground = true}) =>
      '${ServicesRuleTest.import}'
      "${body.contains('Logan') ? "import 'package:fiber_log/fiber_log.dart';\n\n" : ''}"
      "@Job('hash_file'${isBackground ? ', isBackground: true' : ''})\n"
      'final class HashFile extends JobTask {\n'
      '  const HashFile();\n\n'
      '  @override\n'
      '  Future<JobOutcome> run(JobContext context) async {\n'
      '    $body\n'
      '    return const JobOutcome.done();\n'
      '  }\n'
      '}\n\n'
      'abstract interface class HashService {}\n\n'
      '@Service()\n'
      'final class HashServiceImpl extends ServiceImpl implements HashService {}\n';

  @override
  void setUp() {
    rule = BackgroundJobAccess();
    super.setUp();
  }

  Future<void> test_fieldsAndResultOnly() async {
    // Assert
    await assertInFile(
      file: _file,
      code: _taskOf(body: 'final size = 3;\n    if (size < 0) return const JobOutcome.fail("Empty.");'),
    );
  }

  Future<void> test_log() async {
    // Assert
    await assertInFile(
      file: _file,
      code: _taskOf(body: "log.info(message: 'Hashing.');"),
      at: <String>['^log^.info'],
    );
  }

  Future<void> test_analytikaAndDaemon() async {
    // Arrange
    final code = _taskOf(body: 'analytika.track(Object());\n    daemon;');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^analytika^.track', '^daemon^;']);
  }

  Future<void> test_contextService() async {
    // Arrange
    final code = _taskOf(body: 'context.service<HashService>();');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['context.service<HashService>()']);
  }

  Future<void> test_logan() async {
    // Arrange
    final code = _taskOf(body: "Logan.info(message: 'Hashing.');");

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^Logan^.info']);
  }

  Future<void> test_jobsFacade() async {
    // Arrange
    final code = _taskOf(body: 'Jobs.pause();');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^Jobs^.pause']);
  }

  Future<void> test_mainIsolateTaskIsLeftAlone() async {
    // Arrange
    final code = _taskOf(
      body: "log.info(message: 'Hashing.');\n    context.service<HashService>();",
      isBackground: false,
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_events() async {
    // Arrange
    final code = _taskOf(body: 'events;');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^events^;']);
  }
}
