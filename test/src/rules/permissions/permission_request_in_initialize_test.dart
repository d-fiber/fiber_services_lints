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

import 'package:fiber_services_lints/src/rules/permissions/permission_request_in_initialize.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/services_rule_test_base.dart';

void main() => defineReflectiveSuite(() => defineReflectiveTests(PermissionRequestInInitializeTest));

@reflectiveTest
final class PermissionRequestInInitializeTest extends ServicesRuleTest {
  static const String _file = 'src/scan/scan_service.dart';

  static String _fileOf({required String initialize, String helpers = ''}) =>
      '${ServicesRuleTest.import}'
      'abstract interface class ScanService {\n'
      '  Future<PermissionStatus> allowCamera();\n'
      '}\n\n'
      '@Service()\n'
      'final class ScanServiceImpl extends ServiceImpl implements ScanService {\n'
      '  @override\n'
      '  Future<void> initialize() async {\n'
      '$initialize'
      '  }\n\n'
      '  @override\n'
      '  Future<PermissionStatus> allowCamera() => requestCamera();\n'
      '}\n\n'
      'extension on ScanServiceImpl {\n'
      '  Future<PermissionStatus> requestCamera() => permissions.camera.request();\n'
      '$helpers'
      '}\n';

  @override
  void setUp() {
    rule = PermissionRequestInInitialize();
    super.setUp();
  }

  Future<void> test_askedFromAMethod() async {
    // Assert
    await assertInFile(
      file: _file,
      code: _fileOf(initialize: '    await Future<void>.value();\n'),
    );
  }

  Future<void> test_askedInInitialize() async {
    // Arrange
    final code = _fileOf(initialize: '    await permissions.camera.request();\n');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['permissions.camera.request()']);
  }

  Future<void> test_askedInAHelperOfInitialize() async {
    // Arrange
    final code = _fileOf(initialize: '    await requestCamera();\n');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['requestCamera()']);
  }

  Future<void> test_allAskedInInitialize() async {
    // Arrange
    final code = _fileOf(initialize: '    await permissions.request([permissions.camera]);\n');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['permissions.request([permissions.camera])']);
  }
}
