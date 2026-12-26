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
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';
import 'package:fiber_lint/rule_kit.dart';
import 'package:fiber_services_lints/src/rules/lifecycle/service_no_empty_initialize.dart';

/// The quick fix of `service_no_empty_initialize`: removes the empty `initialize()`,
/// its `@override` and the blank line above it.
///
/// ```dart
/// @override
/// Future<void> initialize() async {} // removed
/// ```
final class RemoveEmptyInitialize extends AcrossFilesFix with FileEdits {
  /// The fix kind.
  static const kind = FixKind(
    'fiber.fix.removeEmptyInitialize',
    DartFixKindPriority.standard,
    "Remove the empty 'initialize()'",
  );

  /// The fix for the diagnostic of [context].
  RemoveEmptyInitialize({required super.context}) : super(fixKind: kind);

  @override
  List<TextEdit> get edits {
    final initialize = ServiceNoEmptyInitialize.inUnit(unitResult.unit)
        .where((entry) => entry.name.offset == (diagnosticOffset ?? selectionOffset))
        .firstOrNull;
    if (initialize == null) return const <TextEdit>[];
    final content = unitResult.content;
    var start = content.lastIndexOf('\n', initialize.offset - 1) + 1;
    if (start >= 2 && content.substring(start - 2, start) == '\n\n') start--;
    final end = content.indexOf('\n', initialize.end);
    return <TextEdit>[Deletion(SourceRange(start, (end < 0 ? content.length : end + 1) - start))];
  }
}
