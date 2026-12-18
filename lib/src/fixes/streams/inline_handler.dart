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
import 'package:fiber_services_lints/src/analysis/layout/indentation.dart';
import 'package:fiber_services_lints/src/analysis/layout/member_source.dart';
import 'package:fiber_services_lints/src/analysis/services/misplaced_handler.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';

/// The quick fix of `service_stream_listener_handler` on a simple method
/// given by name: writes it as a function in the `listen`, and removes it
/// from the extension.
///
/// ```dart
/// void listenToUser() => _userSub = sdk.user.listen(showUser);
///
/// void showUser(User user) => _user.value = user;
///
/// // becomes
///
/// void listenToUser() => _userSub = sdk.user.listen((user) => _user.value = user);
/// ```
final class InlineHandler extends ResolvedCorrectionProducer {
  /// The fix kind.
  static const kind = FixKind('fiber.fix.inlineHandler', DartFixKindPriority.standard, 'Write it in the listen');

  /// The fix for the diagnostic of [context].
  InlineHandler({required super.context});

  @override
  CorrectionApplicability get applicability => CorrectionApplicability.singleLocation;

  @override
  FixKind get fixKind => kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final unit = unitResult.unit;
    final offset = diagnosticOffset ?? selectionOffset;
    MisplacedHandler? found;
    for (final service in ServiceDeclaration.inUnit(unit)) {
      for (final misplaced in MisplacedHandler.of(service: service, unit: unit)) {
        if (misplaced.method != null && misplaced.handler.offset == offset) {
          found = misplaced;
        }
      }
    }
    final method = found?.method;
    final parameters = method?.parameters;
    final extension = method?.parent;
    if (found == null || method == null || parameters == null || extension is! BlockClassBody) return;
    final names = <String>[
      for (final parameter in parameters.parameters)
        if (parameter.isRequiredPositional) parameter.name?.lexeme ?? '_',
    ];
    if (names.length != parameters.parameters.length) return;
    final content = unitResult.content;
    final body = method.body;
    final bodyText = content.substring(body.offset, body.end);
    final arrow = body is ExpressionFunctionBody ? bodyText.replaceFirst(RegExp(r';$'), '') : bodyText;
    final from = Indentation.of(content: content, offset: method.offset).length;
    final to = Indentation.of(content: content, offset: found.handler.offset).length;
    final function = '(${names.join(', ')}) ${Indentation.shift(text: arrow, by: to - from)}';
    final members = extension.members;
    final index = members.indexOf(method);
    final source = MemberSource(content);
    final start = index > 0 ? members[index - 1].end : source.startOf(method);
    final end = index > 0 || members.length == 1 ? method.end : source.startOf(members[index + 1]);
    await builder.addDartFileEdit(file, (builder) {
      builder.addSimpleReplacement(SourceRange(found!.handler.offset, found.handler.length), function);
      builder.addDeletion(SourceRange(start, end - start));
    });
  }
}
