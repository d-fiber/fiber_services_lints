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
import 'package:analysis_server_plugin/edit/dart/dart_fix_kind_priority.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';
import 'package:fiber_services_lints/src/analysis/services/value_stream_pair.dart';

/// The quick fix of `observable_in_contract`: in the contract, gives the
/// value getter the type `Observable<T>` and removes the stream, with its
/// comments. The implementation is changed by hand, so the fix is offered
/// one diagnostic at a time.
///
/// ```dart
/// bool get isInit;                 // becomes Observable<bool> get isInit;
/// Stream<bool> get isInitStream;   // removed
/// ```
final class UseObservableInContract extends ResolvedCorrectionProducer {
  /// The fix kind.
  static const kind = FixKind(
    'fiber.fix.useObservableInContract',
    DartFixKindPriority.standard,
    'Give the state as one Observable',
  );

  /// The fix for the diagnostic of [context].
  UseObservableInContract({required super.context});

  @override
  CorrectionApplicability get applicability => CorrectionApplicability.singleLocation;

  @override
  FixKind get fixKind => kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final member = node.thisOrAncestorOfType<MethodDeclaration>();
    final pair = ValueStreamPair.inUnit(unitResult.unit).where((entry) => entry.stream == member).firstOrNull;
    final type = pair?.value.returnType;
    if (pair == null || type == null) return;
    final members = (pair.stream.parent! as BlockClassBody).members;
    final index = members.indexOf(pair.stream);
    final start = index == 0 ? pair.stream.offset : members[index - 1].end;
    await builder.addDartFileEdit(file, (builder) {
      builder
        ..addSimpleReplacement(SourceRange(type.offset, type.length), 'Observable<${pair.type}>')
        ..addDeletion(SourceRange(start, pair.stream.end - start));
    });
  }
}
