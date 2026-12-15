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

import 'package:analysis_server_plugin/edit/dart/correction_producer.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer_plugin/protocol/protocol_common.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:fiber_lint/fiber_lint.dart';

/// Runs a quick fix on the first lint of a file, as `fiber fix` does, so a
/// test reads the code it writes:
///
/// ```dart
/// final unit = await resolve(file: 'src/clock/clock_service.dart', code: code);
/// expect(await FixRunner(unit).fix(MoveContractFirst.new), expected);
/// ```
final class FixRunner {
  /// The resolved file whose first lint is fixed.
  final ResolvedUnitResult unit;

  /// A runner of the fixes of [unit].
  const FixRunner(this.unit);

  /// The text of [unit] once [factory] fixed its first lint, or the text
  /// unchanged when the fix writes nothing.
  Future<String> fix(FixFactory factory) => fixIn(factory: factory, path: unit.path, content: unit.content);

  /// The text [content] of the file at [path] once [factory] fixed the first
  /// lint of [unit], for a fix that writes in another file.
  Future<String> fixIn({required FixFactory factory, required String path, required String content}) async {
    final producer = await producerOf(factory);
    final builder = ChangeBuilder(session: unit.session);
    await producer.compute(builder);
    final edits = <SourceEdit>[
      for (final fileEdit in builder.sourceChange.edits)
        if (fileEdit.file == path) ...fileEdit.edits,
    ];
    return SourceEdit.applySequence(content, edits);
  }

  /// The fix [factory] makes for the first lint of [unit], to read how the
  /// editor and `fiber fix` offer it.
  Future<CorrectionProducer> producerOf(FixFactory factory) async {
    final library = await unit.session.getResolvedLibraryContaining(unit.path);
    final diagnostic = unit.diagnostics.firstWhere((diagnostic) => diagnostic.diagnosticCode.type.name == 'LINT');
    return factory(
      context: CorrectionProducerContext.createResolved(
        libraryResult: library as ResolvedLibraryResult,
        unitResult: unit,
        applyingBulkFixes: true,
        selectionOffset: diagnostic.offset,
        selectionLength: diagnostic.length,
      ),
    );
  }
}
