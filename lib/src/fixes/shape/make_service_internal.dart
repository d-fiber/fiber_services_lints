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

import 'package:analysis_server_plugin/edit/dart/dart_fix_kind_priority.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';
import 'package:fiber_lint/fiber_lint.dart';
import 'package:fiber_services_lints/src/rules/shape/empty_contract_internal.dart';

/// The quick fix of `empty_contract_internal`: writes `isInternal: true` in
/// the `@Service` annotation.
///
/// ```dart
/// @Service() // becomes @Service(isInternal: true)
/// ```
final class MakeServiceInternal extends AcrossFilesFix with FileEdits {
  /// The fix kind.
  static const kind = FixKind(
    'fiber.fix.makeServiceInternal',
    DartFixKindPriority.standard,
    'Make the service internal',
  );

  /// The fix for the diagnostic of [context].
  MakeServiceInternal({required super.context}) : super(fixKind: kind);

  @override
  List<TextEdit> get edits {
    final annotation = EmptyContractInternal.inUnit(unitResult.unit)
        .where((entry) => entry.offset == selectionOffset)
        .firstOrNull;
    if (annotation == null) return const <TextEdit>[];
    final arguments = annotation.arguments;
    final internal = arguments?.arguments
        .whereType<NamedArgument>()
        .where((argument) => argument.name.lexeme == 'isInternal')
        .firstOrNull;
    final TextEdit edit;
    if (arguments == null) {
      edit = Insertion(offset: annotation.end, text: '(isInternal: true)');
    } else if (internal != null) {
      final value = internal.argumentExpression;
      edit = Replacement(range: SourceRange(value.offset, value.length), text: 'true');
    } else if (arguments.arguments.isEmpty) {
      edit = Insertion(offset: arguments.rightParenthesis.offset, text: 'isInternal: true');
    } else {
      edit = Insertion(offset: arguments.arguments.last.end, text: ', isInternal: true');
    }
    return <TextEdit>[edit];
  }
}
