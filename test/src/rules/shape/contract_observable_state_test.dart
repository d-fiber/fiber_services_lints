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

import 'package:fiber_services_lints/src/rules/shape/contract_observable_state.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ContractObservableStateTest);
  });
}

@reflectiveTest
final class ContractObservableStateTest extends ServicesRuleTest {
  static const String _file = 'src/location/location_service.dart';

  @override
  void setUp() {
    rule = ContractObservableState();
    super.setUp();
  }

  static String _fileOf(String members) =>
      '${ServicesRuleTest.import}'
      'abstract interface class LocationService {\n'
      '$members'
      '}\n'
      '\n'
      '@Service()\n'
      'final class LocationServiceImpl extends ServiceImpl implements LocationService {\n'
      '  @override\n'
      '  dynamic noSuchMethod(Invocation invocation) => null;\n'
      '}\n';

  Future<void> test_plainGetter() async {
    // Arrange
    final code = _fileOf('  DateTime? get reportedAt;\n');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^reportedAt^']);
  }

  Future<void> test_list() async {
    // Arrange
    final code = _fileOf('  List<int> get places;\n');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^places^']);
  }

  Future<void> test_observableStreamAndFuture() async {
    // Arrange
    final code = _fileOf(
      '  Observable<bool> get isTracking;\n'
      '\n'
      '  Stream<int> get moves;\n'
      '\n'
      '  Future<int> get first;\n',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_methodsAreLeftAlone() async {
    // Arrange
    final code = _fileOf('  List<int> nearest(int count);\n');

    // Assert
    await assertInFile(file: _file, code: code);
  }

  static String _accessFileOf({required String accessFields, String annotation = '@Service()'}) =>
      '${ServicesRuleTest.import}'
      'final class Access {\n'
      '$accessFields'
      '\n'
      '  Access({required this.name, required this.capability, required this.switchOn});\n'
      '}\n'
      '\n'
      'abstract interface class LocationService {\n'
      '  Access get access;\n'
      '\n'
      '  List<int> get places;\n'
      '}\n'
      '\n'
      '$annotation\n'
      'final class LocationServiceImpl extends ServiceImpl implements LocationService {\n'
      '  @override\n'
      "  late final Access access = Access(name: 'gps', capability: ObservableBoolean(), switchOn: () {});\n"
      '\n'
      '  @override\n'
      '  final List<int> places = <int>[];\n'
      '}\n';

  Future<void> test_finalFieldOfAFixedType() async {
    // Arrange
    final code = _accessFileOf(
      accessFields:
          '  final String name;\n'
          '  final Observable<bool> capability;\n'
          '  final void Function() switchOn;\n',
    );

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^places^']);
  }

  Future<void> test_finalFieldOfATypeWithAFieldThatChanges() async {
    // Arrange
    final code = _accessFileOf(
      accessFields:
          '  String name;\n'
          '  final Observable<bool> capability;\n'
          '  final void Function() switchOn;\n',
    );

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^access^', '^places^']);
  }

  Future<void> test_internalContract() async {
    // Arrange
    final code = _accessFileOf(
      accessFields:
          '  String name;\n'
          '  final Observable<bool> capability;\n'
          '  final void Function() switchOn;\n',
      annotation: '@Service(isInternal: true)',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }
}
