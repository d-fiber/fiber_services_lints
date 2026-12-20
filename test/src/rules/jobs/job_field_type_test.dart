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

import 'package:fiber_services_lints/src/rules/jobs/job_field_type.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(JobFieldTypeTest);
  });
}

@reflectiveTest
final class JobFieldTypeTest extends ServicesRuleTest {
  static const String _file = 'src/photos/photo_service.dart';

  static String _jobOf(String fields) =>
      '${ServicesRuleTest.import}'
      "${fields.contains('Uint8List') ? "import 'dart:typed_data';\n\n" : ''}"
      'enum Size { small, large }\n\n'
      'extension type const PhotoId(String value) {}\n\n'
      'extension type const MaybeId(String? value) {}\n\n'
      "@Job('upload_photo')\n"
      'final class UploadPhoto extends JobTask {\n'
      '$fields'
      '\n  UploadPhoto(${[for (final match in RegExp(r'(\w+);').allMatches(fields))
        if (!fields.contains('static int ${match[1]}')) 'this.${match[1]}'].join(', ')});\n'
      '}\n';

  @override
  void setUp() {
    rule = JobFieldType();
    super.setUp();
  }

  Future<void> test_storedTypes() async {
    // Arrange
    final code = _jobOf(
      '  final int count;\n  final double? ratio;\n  final bool isPublic;\n  final String path;\n'
      '  final DateTime? at;\n  final Duration delay;\n  final Uint8List bytes;\n  final Size size;\n'
      '  final PhotoId? id;\n',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_list() async {
    // Assert
    await assertInFile(file: _file, code: _jobOf('  final List<String> paths;\n'), at: <String>['^paths^;']);
  }

  Future<void> test_notFinal() async {
    // Assert
    await assertInFile(file: _file, code: _jobOf('  String path;\n'), at: <String>['^path^;']);
  }

  Future<void> test_extensionTypeOverANullable() async {
    // Assert
    await assertInFile(file: _file, code: _jobOf('  final MaybeId id;\n'), at: <String>['final MaybeId ^id^;']);
  }

  Future<void> test_messageNamesTheType() async {
    // Arrange
    final unit = await resolve(file: _file, code: _jobOf('  final List<String> paths;\n'));

    // Act
    final message = unit.diagnostics.single.message;

    // Assert
    expect(
      message,
      "The field 'paths' is of type List<String>, which the queue cannot store: the queue saves a job until it runs, "
      'from its final fields of the types it stores.',
    );
  }
}
