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

import 'package:analyzer/diagnostic/diagnostic.dart';
import 'package:fiber_services_lints/src/rules/shape/service_json_by_hand.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ServiceJsonByHandTest);
  });
}

@reflectiveTest
final class ServiceJsonByHandTest extends ServicesRuleTest {
  static const String _file = 'src/tasks/task_service.dart';

  static const String _toJson =
      'Object? _costToJson(Cost cost) => <String, Object>{_minorUnitsKey: cost.minorUnits, _currencyKey: cost.code};\n\n';

  static const String _fromJson =
      'Cost _costFromJson(Object json) {\n'
      '  if (json is! Map<String, Object?>) {\n'
      "    throw const FormatException('A budget is a JSON object.');\n"
      '  }\n'
      '  final minorUnits = json[_minorUnitsKey];\n'
      '  final code = json[_currencyKey];\n'
      '  if (minorUnits is! int || code is! String) {\n'
      "    throw const FormatException('No budget.');\n"
      '  }\n'
      '  return Cost(minorUnits: minorUnits, code: code);\n'
      '}\n\n';

  static const String _keys =
      "const String _minorUnitsKey = 'minor_units';\n\n"
      "const String _currencyKey = 'currency';\n\n";

  @override
  void setUp() {
    rule = ServiceJsonByHand();
    super.setUp();
    write(
      file: 'models/tasks/cost.dart',
      code:
          'final class Cost {\n'
          '  final int minorUnits;\n\n'
          '  final String code;\n\n'
          '  const Cost({required this.minorUnits, required this.code});\n\n'
          '  factory Cost.fromJson(Object? json) => const Cost(minorUnits: 0, code: "EUR");\n\n'
          '  Map<String, Object?> toJson() => <String, Object?>{};\n'
          '}\n',
    );
  }

  /// The file of `TaskService`, with [top] above its contract and [helpers]
  /// in the extension of its implementation.
  static String _fileOf({String top = '', String helpers = ''}) =>
      "${ServicesRuleTest.import}import '../../models/tasks/cost.dart';\n\n"
      '$top'
      'abstract interface class TaskService {\n'
      '  Cost budget();\n'
      '}\n\n'
      '@Service()\n'
      'final class TaskServiceImpl extends ServiceImpl implements TaskService {\n'
      '  @override\n'
      '  Cost budget() => readBudget();\n'
      '}\n\n'
      'extension on TaskServiceImpl {\n'
      "  Cost readBudget() => const Cost(minorUnits: 0, code: 'EUR');\n"
      '$helpers'
      '}\n';

  static List<String> _messagesOf(List<Diagnostic> diagnostics) => <String>[
    for (final diagnostic in diagnostics)
      if (diagnostic.diagnosticCode.type.name == 'LINT') diagnostic.message,
  ];

  Future<void> test_functionsByHandWithTheirKeys() async {
    // Arrange
    final code = _fileOf(top: '$_keys$_toJson$_fromJson');

    // Act
    final unit = await resolve(file: _file, code: code);

    // Assert
    expect(_messagesOf(unit.diagnostics), <String>[
      "'_costToJson' writes a 'Cost' as JSON by hand, with '_minorUnitsKey', '_currencyKey': the model carries its "
          "JSON, '@Json() final class Cost' with 'factory Cost.fromJson(Object? json)' and "
          "'Map<String, Object?> toJson()'.",
      "'_costFromJson' reads a 'Cost' from JSON by hand, with '_minorUnitsKey', '_currencyKey': the model carries "
          "its JSON, '@Json() final class Cost' with 'factory Cost.fromJson(Object? json)' and "
          "'Map<String, Object?> toJson()'.",
    ]);
  }

  Future<void> test_helperOfTheExtension() async {
    // Arrange
    final code = _fileOf(
      helpers: "\n  Object? writeCost(Cost cost) => <String, Object>{'minor_units': cost.minorUnits};\n",
    );

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^writeCost^(Cost']);
  }

  Future<void> test_keyReadElsewhereIsNotNamed() async {
    // Arrange
    final code = _fileOf(
      top:
          "const String _minorUnitsKey = 'minor_units';\n\n"
          'Object? _costToJson(Cost cost) => <String, Object>{_minorUnitsKey: cost.minorUnits};\n\n',
      helpers: '\n  String readKey() => _minorUnitsKey;\n',
    );

    // Act
    final unit = await resolve(file: _file, code: code);

    // Assert
    expect(_messagesOf(unit.diagnostics).single, startsWith("'_costToJson' writes a 'Cost' as JSON by hand: "));
  }

  Future<void> test_callsOfTheModelAreLeftAlone() async {
    // Arrange
    final code = _fileOf(
      helpers:
          '\n  Cost readCost(Object? body) => Cost.fromJson(body);\n\n'
          '  Map<String, Object?> writeCost(Cost cost) => cost.toJson();\n',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_mapOfAnotherTypeIsLeftAlone() async {
    // Arrange
    final code = _fileOf(helpers: "\n  Map<String, int> countsOf(int count) => <String, int>{'count': count};\n");

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_listOfModelsIsLeftAlone() async {
    // Arrange
    final code = _fileOf(
      helpers: '\n  List<Cost> costsIn(Cost total) => <Cost>[for (var index = 0; index < 2; index++) total];\n',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_fileOutOfSrcIsLeftAlone() async {
    // Arrange
    final code =
        "import 'tasks/cost.dart';\n\n"
        'Object? costToJson(Cost cost) => <String, Object>{"minor_units": cost.minorUnits};\n';

    // Assert
    await assertInFile(file: 'models/cost_json.dart', code: code);
  }
}
