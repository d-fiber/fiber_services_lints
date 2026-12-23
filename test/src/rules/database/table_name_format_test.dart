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

import 'package:fiber_services_lints/src/fixes/database/write_table_name_in_snake_case.dart';
import 'package:fiber_services_lints/src/rules/database/table_name_format.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(TableNameFormatTest);
  });
}

@reflectiveTest
final class TableNameFormatTest extends ServicesRuleTest {
  static const String _file = 'models/books/book.dart';

  static String _tableOf({required String annotation, String field = '  final String title;\n'}) =>
      '${ServicesRuleTest.import}'
      '$annotation\n'
      'final class Book {\n'
      '$field'
      '\n'
      '  const Book({required this.title});\n'
      '}\n';

  @override
  void setUp() {
    rule = TableNameFormat();
    super.setUp();
  }

  Future<void> test_snakeCase() async {
    // Assert
    await assertInFile(
      file: _file,
      code: _tableOf(
        annotation: "@Table(name: 'book_tags')",
        field: "  @ColumnName('book_title')\n  final String title;\n",
      ),
    );
  }

  Future<void> test_tableInCamelCase() async {
    // Assert
    await assertInFile(
      file: _file,
      code: _tableOf(annotation: "@Table(name: 'bookTags')"),
      at: <String>["'bookTags'"],
    );
  }

  Future<void> test_viewInCamelCase() async {
    // Assert
    await assertInFile(
      file: _file,
      code: _tableOf(annotation: "@DatabaseView(name: 'bookCounts', query: 'SELECT 1')"),
      at: <String>["'bookCounts'"],
    );
  }

  Future<void> test_columnWithDoubleUnderscore() async {
    // Assert
    await assertInFile(
      file: _file,
      code: _tableOf(annotation: '@Table()', field: "  @ColumnName('book__title')\n  final String title;\n"),
      at: <String>["'book__title'"],
    );
  }

  Future<void> test_renamedFromIsLeftAlone() async {
    // Assert
    await assertInFile(
      file: _file,
      code: _tableOf(annotation: "@Table(name: 'books', renamedFrom: 'Books')"),
    );
  }

  Future<void> test_messageNamesWhatItNames() async {
    // Arrange
    final unit = await resolve(
      file: _file,
      code: _tableOf(annotation: "@Table(name: 'bookTags')"),
    );

    // Act
    final diagnostic = unit.diagnostics.singleWhere((each) => each.diagnosticCode == TableNameFormat.code);

    // Assert
    expect(diagnostic.message, startsWith("The table name 'bookTags' is not in snake_case starting with a letter"));
    expect(diagnostic.correctionMessage, "Name it in snake_case, starting with a letter, such as 'book_tags'.");
  }

  Future<void> test_fixRewritesANameTheBuildRefused() async {
    // Arrange
    final unit = await resolve(
      file: _file,
      code: _tableOf(annotation: "@Table(name: 'bookTags')"),
    );

    // Act
    final fixed = await FixRunner(unit).fix(WriteTableNameInSnakeCase.new);

    // Assert
    expect(fixed, _tableOf(annotation: "@Table(name: 'book_tags')"));
  }

  Future<void> test_fixKeepsTheRowsOfAStoredTable() async {
    // Arrange
    final unit = await resolve(
      file: _file,
      code: _tableOf(annotation: "@Table(name: 'book__tags')"),
    );

    // Act
    final fixed = await FixRunner(unit).fix(WriteTableNameInSnakeCase.new);

    // Assert
    expect(fixed, _tableOf(annotation: "@Table(name: 'book_tags', renamedFrom: 'book__tags')"));
  }

  Future<void> test_fixKeepsTheValuesOfAStoredColumn() async {
    // Arrange
    final unit = await resolve(
      file: _file,
      code: _tableOf(annotation: '@Table()', field: "  @ColumnName('book__title')\n  final String title;\n"),
    );

    // Act
    final fixed = await FixRunner(unit).fix(WriteTableNameInSnakeCase.new);

    // Assert
    expect(
      fixed,
      _tableOf(
        annotation: '@Table()',
        field: "  @ColumnName('book_title')\n  @RenamedFrom('book__title')\n  final String title;\n",
      ),
    );
  }

  Future<void> test_fixLeavesATableRenamedOnce() async {
    // Arrange
    final code = _tableOf(annotation: "@Table(name: 'book__tags', renamedFrom: 'tags')");
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(WriteTableNameInSnakeCase.new);

    // Assert
    expect(fixed, code);
  }

  Future<void> test_fixRewritesAView() async {
    // Arrange
    final unit = await resolve(
      file: _file,
      code: _tableOf(annotation: "@DatabaseView(name: 'book__counts', query: 'SELECT 1')"),
    );

    // Act
    final fixed = await FixRunner(unit).fix(WriteTableNameInSnakeCase.new);

    // Assert
    expect(fixed, _tableOf(annotation: "@DatabaseView(name: 'book_counts', query: 'SELECT 1')"));
  }
}
