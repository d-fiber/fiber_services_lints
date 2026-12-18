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

/// Runs every quick fix on each case of the corpus until a pass finds
/// nothing to fix, then checks that the code compiles, that no rule reports
/// anything, and that the files are exactly those of `after/`.
///
/// The package depends on fiber_services, a Flutter package, so these tests
/// need the Flutter SDK and stay out of `dart test`:
///
/// ```sh
/// dart test -P convergence
/// ```
///
/// With `CONVERGENCE_WRITE=1`, a case whose files differ has its `after/`
/// written again, to be read in the diff before it is committed.
@Tags(<String>['convergence'])
library;

import 'dart:io';

import 'package:test/test.dart';

import 'convergence_package.dart';

void main() {
  late ConvergencePackage package;

  setUpAll(() async => package = await ConvergencePackage.create());

  tearDownAll(() => package.delete());

  for (final name in ConvergenceCorpus.cases) {
    test(name, () async {
      // Arrange
      final before = ConvergenceCorpus.filesOf(name: name, folder: 'before');
      final after = ConvergenceCorpus.filesOf(name: name, folder: 'after');

      // Act
      final fixed = await package.fix(before);
      final left = await package.diagnosticsOf(fixed.keys);

      // Assert
      if (Platform.environment['CONVERGENCE_WRITE'] == '1') ConvergenceCorpus.write(name: name, files: fixed);
      expect(<String, List<String>>{
        for (final entry in left.entries)
          if (entry.value.isNotEmpty)
            entry.key: <String>[
              for (final diagnostic in entry.value) '${diagnostic.diagnosticCode.lowerCaseName}: ${diagnostic.message}',
            ],
      }, isEmpty);
      expect(fixed, after);
    });
  }
}
