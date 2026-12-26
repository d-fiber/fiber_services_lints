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

import 'package:fiber_services_lints/src/rules/shape/service_getter_no_work.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/services_rule_test_base.dart';

void main() => defineReflectiveSuite(() => defineReflectiveTests(ServiceGetterNoWorkTest));

@reflectiveTest
final class ServiceGetterNoWorkTest extends ServicesRuleTest {
  static const String _file = 'src/images/image_cache_service.dart';

  @override
  void setUp() {
    rule = ServiceGetterNoWork();
    super.setUp();
  }

  static String _fileOf({required String members, String extension = ''}) =>
      '${ServicesRuleTest.import}'
      'abstract interface class ImageCacheService {\n'
      '  int get usedBytes;\n'
      '}\n'
      '\n'
      '@Service()\n'
      'final class ImageCacheServiceImpl extends ServiceImpl implements ImageCacheService {\n'
      '  final List<int> _sizes = <int>[];\n'
      '  final ObservableBoolean _isFull = ObservableBoolean();\n'
      '\n'
      '$members'
      '}\n'
      '\n'
      'extension on ImageCacheServiceImpl {\n'
      '$extension'
      '}\n';

  Future<void> test_fold() async {
    // Arrange
    final code = _fileOf(
      members: '  @override\n  int get usedBytes => _sizes.fold(0, (total, size) => total + size);\n',
    );

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^usedBytes^ =>']);
  }

  Future<void> test_loop() async {
    // Arrange
    final code = _fileOf(
      members:
          '  @override\n'
          '  int get usedBytes {\n'
          '    var total = 0;\n'
          '    for (final size in _sizes) {\n'
          '      total += size;\n'
          '    }\n'
          '    return total;\n'
          '  }\n',
    );

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^usedBytes^ {']);
  }

  Future<void> test_methodThatWorks() async {
    // Arrange
    final code = _fileOf(
      members: '  @override\n  int get usedBytes => sumSizes();\n',
      extension: '  int sumSizes() => _sizes.where((size) => size > 0).length;\n',
    );

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^usedBytes^ =>']);
  }

  Future<void> test_readsAField() async {
    // Arrange
    final code = _fileOf(
      members: '  @override\n  int get usedBytes => _sizes.length;\n\n  Observable<bool> get isFull => _isFull.observable();\n',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_getterOfTheExtension() async {
    // Arrange
    final code = _fileOf(
      members: '  @override\n  int get usedBytes => _sizes.length;\n',
      extension: '  bool get hasLarge => _sizes.where((size) => size > 9).isNotEmpty;\n',
    );

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^hasLarge^']);
  }
}
