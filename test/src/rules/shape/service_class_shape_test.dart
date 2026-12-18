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

import 'package:fiber_services_lints/src/fixes/shape/write_service_class_shape.dart';
import 'package:fiber_services_lints/src/rules/shape/service_class_shape.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ServiceClassShapeTest);
  });
}

@reflectiveTest
final class ServiceClassShapeTest extends ServicesRuleTest {
  static const String _file = 'src/config/config_service.dart';

  static const String _impl =
      '@Service()\n'
      'final class ConfigServiceImpl extends ServiceImpl implements ConfigService {\n'
      '  @override\n'
      "  String get value => '';\n"
      '}\n';

  @override
  void setUp() {
    rule = ServiceClassShape();
    super.setUp();
  }

  Future<void> test_canonical() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}'
        'abstract interface class ConfigService {\n'
        '  String get value;\n'
        '\n'
        "  static const String none = '';\n"
        '}\n'
        '\n'
        '$_impl';

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_implementationNotFinal() async {
    // Arrange
    final code =
        '${ServicesRuleTest.import}abstract interface class ConfigService {\n  String get value;\n}\n\n'
        '${_impl.replaceFirst('final class', 'class')}';

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['ConfigServiceImpl']);
  }

  Future<void> test_implementationBase() async {
    // Arrange
    final code =
        '${ServicesRuleTest.import}abstract interface class ConfigService {\n  String get value;\n}\n\n'
        '${_impl.replaceFirst('final class', 'base class')}';

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['ConfigServiceImpl']);
  }

  Future<void> test_contractAbstractWithBody() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}'
        'abstract class ConfigService {\n'
        '  String get value;\n'
        '\n'
        '  bool get isSet => value.isNotEmpty;\n'
        '}\n'
        '\n'
        '@Service()\n'
        'final class ConfigServiceImpl extends ServiceImpl implements ConfigService {\n'
        '  @override\n'
        "  String get value => '';\n"
        '\n'
        '  @override\n'
        '  bool get isSet => false;\n'
        '}\n';

    // Assert
    await assertInFile(
      file: _file,
      code: code,
      at: <String>['abstract class ^ConfigService^', 'bool get ^isSet^ => value.isNotEmpty;'],
    );
  }

  Future<void> test_contractField() async {
    // Arrange
    final code =
        '${ServicesRuleTest.import}abstract interface class ConfigService {\n'
        "  final String value = '';\n"
        '}\n\n$_impl';

    // Assert
    await assertInFile(file: _file, code: code, at: <String>["^value^ = ''"]);
  }

  Future<void> test_noContractLeftToServiceImplContract() async {
    // Arrange
    const code = '${ServicesRuleTest.import}@Service()\nclass ConfigServiceImpl extends ServiceImpl {}\n';

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_contractOfAnotherFileLeftAlone() async {
    // Arrange
    write(file: 'src/config/config.dart', code: 'abstract class ConfigService {\n  String get value;\n}\n');
    final code = "${ServicesRuleTest.import}import 'config.dart';\n\n$_impl";

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_messageGivesTheDeclaration() async {
    // Arrange
    final code =
        '${ServicesRuleTest.import}abstract interface class ConfigService {\n  String get value;\n}\n\n'
        '${_impl.replaceFirst('final class', 'class')}';
    final unit = await resolve(file: _file, code: code);

    // Act
    final message = unit.diagnostics.single.message;

    // Assert
    expect(message, "'ConfigServiceImpl' is a service: declare it 'final class ConfigServiceImpl'.");
  }

  Future<void> test_fixWritesFinal() async {
    // Arrange
    final code =
        '${ServicesRuleTest.import}abstract interface class ConfigService {\n  String get value;\n}\n\n'
        '${_impl.replaceFirst('final class', 'base class')}';
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(WriteServiceClassShape.new);

    // Assert
    expect(fixed, code.replaceFirst('base class', 'final class'));
  }

  Future<void> test_fixWritesAbstractInterface() async {
    // Arrange
    final code = '${ServicesRuleTest.import}abstract class ConfigService {\n  String get value;\n}\n\n$_impl';
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(WriteServiceClassShape.new);

    // Assert
    expect(fixed, code.replaceFirst('abstract class', 'abstract interface class'));
  }

  Future<void> test_fixOnABodyLeavesItWhenTheModifiersAreRight() async {
    // Arrange
    final code =
        '${ServicesRuleTest.import}abstract interface class ConfigService {\n'
        '  String get value;\n\n  bool get isSet => value.isNotEmpty;\n}\n\n'
        '${_impl.replaceFirst('}\n', '\n  @override\n  bool get isSet => false;\n}\n')}';
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(WriteServiceClassShape.new);

    // Assert
    expect(fixed, code);
  }
}
