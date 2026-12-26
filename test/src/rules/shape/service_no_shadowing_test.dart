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

import 'package:fiber_services_lints/src/rules/shape/service_no_shadowing.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/services_rule_test_base.dart';

void main() => defineReflectiveSuite(() => defineReflectiveTests(ServiceNoShadowingTest));

@reflectiveTest
final class ServiceNoShadowingTest extends ServicesRuleTest {
  static const String _file = 'src/timer/countdown_service.dart';

  @override
  void setUp() {
    rule = ServiceNoShadowing();
    super.setUp();
  }

  static String _fileOf({required String members, String extension = ''}) =>
      '${ServicesRuleTest.import}'
      'abstract interface class CountdownService {\n'
      '  Observable<int> get remaining;\n'
      '\n'
      '  void start(int remaining);\n'
      '}\n'
      '\n'
      '@Service()\n'
      'final class CountdownServiceImpl extends ServiceImpl implements CountdownService {\n'
      '  final ObservableObject<int> _remaining = ObservableObject<int>();\n'
      '\n'
      '  @override\n'
      '  Observable<int> get remaining => _remaining.observable();\n'
      '\n'
      '  @override\n'
      '  void start(int remaining) => setRemaining(remaining);\n'
      '$members'
      '}\n'
      '\n'
      'extension on CountdownServiceImpl {\n'
      '  void setRemaining(int remaining) {}\n'
      '$extension'
      '}\n';

  Future<void> test_localNamedAsAGetterOfTheContract() async {
    // Arrange
    final code = _fileOf(
      members: '',
      extension: '\n  void tick() {\n    final remaining = 1;\n    print(remaining);\n  }\n',
    );

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^remaining^ = 1']);
  }

  Future<void> test_parameterOfAHelper() async {
    // Arrange
    final code = _fileOf(members: '', extension: '\n  void tick(int remaining) {}\n');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['void tick(int ^remaining^)']);
  }

  Future<void> test_parameterOfAHandler() async {
    // Arrange
    final code = _fileOf(members: '', extension: '\n  void watch() => _remaining.stream.listen((remaining) {});\n');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['(^remaining^) {}']);
  }

  Future<void> test_overridesAndSettersKeepTheirNames() async {
    // Arrange
    final code = _fileOf(members: '');

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_otherName() async {
    // Arrange
    final code = _fileOf(
      members: '',
      extension: '\n  void tick() {\n    final nextRemaining = 1;\n    print(nextRemaining);\n  }\n',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_localNamedAsATool() async {
    // Arrange
    final code = _fileOf(
      members: '',
      extension: '\n  void tick() {\n    final events = <int>[1];\n    print(events);\n  }\n',
    );

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['final ^events^ =']);
  }
}
