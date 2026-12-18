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

import 'package:fiber_services_lints/src/analysis/layout/indentation.dart';
import 'package:test/test.dart';

void main() {
  group('Indentation', () {
    test('of reads the spaces that start the line of an offset', () {
      // Arrange
      const content = 'class A {\n    int x = 0;\n}\n';

      // Act
      final indentation = Indentation.of(content: content, offset: content.indexOf('x'));

      // Assert
      expect(indentation, '    ');
    });

    test('shift leaves the text when it moves by nothing', () {
      // Act
      final shifted = Indentation.shift(text: 'a\n  b', by: 0);

      // Assert
      expect(shifted, 'a\n  b');
    });

    test('shift moves the lines after the first to the right', () {
      // Act
      final shifted = Indentation.shift(text: 'a {\n  b;\n\n}', by: 2);

      // Assert
      expect(shifted, 'a {\n    b;\n\n  }');
    });

    test('shift moves the lines to the left, never past their spaces', () {
      // Act
      final shifted = Indentation.shift(text: 'a {\n      b;\n c;\n    }', by: -4);

      // Assert
      expect(shifted, 'a {\n  b;\nc;\n}');
    });
  });
}
