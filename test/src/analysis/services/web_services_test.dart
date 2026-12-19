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

import 'package:fiber_services_lints/src/rules/naming/service_impl_name.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(WebServicesTest);
  });
}

/// The rules read the services of `fiber_web_services`, the services side
/// of the web projects, as those of `fiber_services`.
@reflectiveTest
final class WebServicesTest extends ServicesRuleTest {
  static const String _file = 'src/clock/clock_service.dart';

  static const String _import = "import 'package:fiber_web_services/fiber_web_services.dart';\n\n";

  @override
  void setUp() {
    rule = ServiceImplName();
    newPackage('fiber_web_services').addFile(
      'lib/fiber_web_services.dart',
      'final class Service {\n'
          '  final bool isInternal;\n\n'
          '  const Service({this.isInternal = false});\n'
          '}\n\n'
          'abstract class ServiceImpl {\n'
          '  const ServiceImpl();\n'
          '}\n',
    );
    newPackage('other_services').addFile(
      'lib/other_services.dart',
      'final class Service {\n  const Service();\n}\n\nabstract class ServiceImpl {\n  const ServiceImpl();\n}\n',
    );
    super.setUp();
  }

  Future<void> test_webServiceRead() async {
    // Arrange
    const code =
        '${_import}abstract interface class ClockService {}\n\n'
        '@Service(isInternal: true)\n'
        'final class SystemClockService extends ServiceImpl implements ClockService {}\n';

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['SystemClockService']);
  }

  Future<void> test_otherPackageNotRead() async {
    // Arrange
    const code =
        "import 'package:other_services/other_services.dart';\n\n"
        'abstract interface class ClockService {}\n\n'
        '@Service()\n'
        'final class SystemClockService extends ServiceImpl implements ClockService {}\n';

    // Assert
    await assertInFile(file: _file, code: code);
  }
}
