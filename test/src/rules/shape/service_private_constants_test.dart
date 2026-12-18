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

import 'package:fiber_services_lints/src/fixes/shape/toggle_top_level_privacy.dart';
import 'package:fiber_services_lints/src/rules/shape/service_private_constants.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ServicePrivateConstantsTest);
  });
}

@reflectiveTest
final class ServicePrivateConstantsTest extends ServicesRuleTest {
  static const String _file = 'src/location/location_service.dart';

  static String _service(String top) =>
      '${ServicesRuleTest.import}'
      '$top\n'
      '\n'
      'abstract interface class LocationService {}\n'
      '\n'
      '@Service()\n'
      'final class LocationServiceImpl extends ServiceImpl implements LocationService {\n'
      '  double get radius => earthRadiusMeters;\n'
      '}\n';

  @override
  void setUp() {
    rule = ServicePrivateConstants();
    super.setUp();
  }

  Future<void> test_privateConstant() async {
    // Arrange
    final code = _service('const double earthRadiusMeters = 6371000;').replaceAll('earthRadius', '_earthRadius');

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_publicConstant() async {
    // Arrange
    final code = _service('const double earthRadiusMeters = 6371000;');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['const double ^earthRadiusMeters^']);
  }

  Future<void> test_publicVariableOfTheModels() async {
    // Arrange
    const code = 'const double earthRadiusMeters = 6371000;\n';

    // Assert
    await assertInFile(file: 'models/location/earth.dart', code: code);
  }

  Future<void> test_readFromAnotherFile() async {
    // Arrange
    write(file: _file, code: _service('const double earthRadiusMeters = 6371000;'));
    const code =
        "import 'package:test/src/location/location_service.dart';\n"
        '\n'
        'double radius() => earthRadiusMeters;\n';

    // Assert
    await assertInFile(file: 'src/maps/map_service.dart', code: code, at: <String>['=> ^earthRadiusMeters^']);
  }

  Future<void> test_fixMakesItPrivate() async {
    // Arrange
    final code = _service('const double earthRadiusMeters = 6371000;');
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(ToggleTopLevelPrivacy.new);

    // Assert
    expect(fixed, code.replaceAll('earthRadius', '_earthRadius'));
  }

  Future<void> test_fixWhenThePrivateNameIsTaken() async {
    // Arrange
    final code = _service('const double earthRadiusMeters = 6371000;\n\nconst double _earthRadiusMeters = 1;');
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(ToggleTopLevelPrivacy.new);

    // Assert
    expect(fixed, code);
  }
}
