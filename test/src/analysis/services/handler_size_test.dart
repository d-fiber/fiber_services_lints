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

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:fiber_services_lints/src/analysis/services/handler_size.dart';
import 'package:test/test.dart';

void main() {
  /// The size of the body of the function `handler` in [code].
  HandlerSize sizeOf(String code) {
    final unit = parseString(content: code).unit;
    final function = unit.declarations.whereType<FunctionDeclaration>().single;
    return HandlerSize.of(function.functionExpression.body);
  }

  group('HandlerSize', () {
    test('an arrow body is one statement', () {
      // Act
      final size = sizeOf('void handler(int value) => print(value);');

      // Assert
      expect(size.isSimple, isTrue);
      expect(size.statements, 1);
    });

    test('a block counts its statements', () {
      // Act
      final size = sizeOf('''
int handler(int value) {
  final doubled = value * 2;
  if (doubled > 4) print(doubled);
  return doubled;
}''');

      // Assert
      expect(size.statements, 4);
      expect(size.isSimple, isFalse);
      expect(size.reason, '4 statements, more than ${HandlerSize.maxSimpleStatements}');
    });

    test('a return without a value does not count', () {
      // Act
      final size = sizeOf('''
void handler(bool isOnline) {
  if (!isOnline) return;
  print(isOnline);
}''');

      // Assert
      expect(size.statements, 2);
    });

    final structures = <String, String>{
      'for (final item in [value]) { print(item); }': 'a loop',
      'print([for (final item in [value]) item]);': 'a loop',
      'while (value > 0) { value--; }': 'a loop',
      'do { value--; } while (value > 0);': 'a loop',
      'try { print(value); } on Exception catch (_) {}': "a 'try'",
      'switch (value) { case 1: print(value); }': "a 'switch'",
      'print(switch (value) { 1 => 1, _ => 0 });': "a 'switch'",
      'print(() => value);': 'a function of its own',
      'void inner() {} inner();': 'a function of its own',
    };
    for (final MapEntry(key: statement, value: reason) in structures.entries) {
      test('$reason makes a handler complex: $statement', () {
        // Act
        final size = sizeOf('void handler(int value) { $statement }');

        // Assert
        expect(size.isSimple, isFalse);
        expect(size.reason, reason);
      });
    }
  });
}
