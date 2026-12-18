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
import 'package:fiber_services_lints/src/rules/shape/service_enum_in_its_file.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ServiceEnumInItsFileTest);
  });
}

@reflectiveTest
final class ServiceEnumInItsFileTest extends ServicesRuleTest {
  static const String _file = 'src/flags/feature_flag_service.dart';

  static String _service(String name) =>
      '${ServicesRuleTest.import}'
      'enum $name { server, override }\n'
      '\n'
      'abstract interface class FeatureFlagService {}\n'
      '\n'
      '@Service()\n'
      'final class FeatureFlagServiceImpl extends ServiceImpl implements FeatureFlagService {\n'
      '  $name source = $name.server;\n'
      '}\n';

  @override
  void setUp() {
    rule = ServiceEnumInItsFile();
    super.setUp();
  }

  Future<void> test_publicEnum() async {
    // Assert
    await assertInFile(file: _file, code: _service('FlagSource'));
  }

  Future<void> test_privateEnum() async {
    // Assert
    await assertInFile(file: _file, code: _service('_FlagSource'), at: <String>['enum ^_FlagSource^']);
  }

  Future<void> test_readFromAnotherFile() async {
    // Arrange
    write(file: _file, code: _service('FlagSource'));
    const code =
        "import 'package:test/src/flags/feature_flag_service.dart';\n"
        '\n'
        'FlagSource sourceOf() => FlagSource.server;\n';

    // Assert
    await assertInFile(
      file: 'src/flags/flag_report_service.dart',
      code: code,
      at: <String>['^FlagSource^ sourceOf', '=> ^FlagSource^.server'],
    );
  }

  Future<void> test_fixMakesItPublic() async {
    // Arrange
    final unit = await resolve(file: _file, code: _service('_FlagSource'));

    // Act
    final fixed = await FixRunner(unit).fix(ToggleTopLevelPrivacy.new);

    // Assert
    expect(fixed, _service('FlagSource'));
  }
}
