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
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';
import 'package:fiber_services_lints/src/analysis/layout/indentation.dart';
import 'package:fiber_services_lints/src/analysis/services/extraction.dart';
import 'package:fiber_services_lints/src/analysis/services/listener_method.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_extension.dart';

/// The quick fix of `service_stream_listener_alone`: moves the statements a
/// `listenTo` method holds besides its subscription to a new method of the
/// extension, called right after the `listenTo` method where it is called,
/// or right before it for the statements that come before the
/// subscription, so that they keep their order.
///
/// ```dart
/// listenToNetwork();
///
/// void listenToNetwork() {
///   _networkSub = daemon.network.stream.listen(syncWhenOnline);
///   log.sync.following();
/// }
///
/// // becomes
///
/// listenToNetwork();
/// logFollowing();
///
/// void listenToNetwork() {
///   _networkSub = daemon.network.stream.listen(syncWhenOnline);
/// }
///
/// void logFollowing() => log.sync.following();
/// ```
///
/// A second subscription moves alone, to a method `listenTo` and what its
/// stream gives; the other statements move together. The fix writes
/// nothing when the `listenTo` method is not called at exactly one place,
/// as a statement, when the statements read a local variable or a
/// parameter, or when they await and that place cannot.
final class MoveOutOfListener extends ResolvedCorrectionProducer {
  /// The fix kind.
  static const kind = FixKind(
    'fiber.fix.moveOutOfListener',
    DartFixKindPriority.standard,
    'Move it to a method called next to it',
  );

  /// The fix for the diagnostic of [context].
  MoveOutOfListener({required super.context});

  @override
  CorrectionApplicability get applicability => CorrectionApplicability.singleLocation;

  @override
  FixKind get fixKind => kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final unit = unitResult.unit;
    final offset = diagnosticOffset ?? selectionOffset;
    ListenerMethod? listener;
    ServiceDeclaration? owner;
    Statement? reported;
    for (final service in ServiceDeclaration.inUnit(unit)) {
      for (final candidate in ListenerMethod.of(service: service, unit: unit)) {
        for (final statement in candidate.extra) {
          if (statement.offset == offset) {
            listener = candidate;
            owner = service;
            reported = statement;
          }
        }
      }
    }
    final element = listener?.method.declaredFragment?.element;
    if (listener == null || owner == null || reported == null || element == null) return;
    final calls = _Calls(element);
    unit.accept(calls);
    if (calls.found.length != 1 || calls.isUsedElsewhere) return;
    final call = calls.found.single;
    final statements = (listener.method.body as BlockFunctionBody).block.statements;
    final subscription = statements
        .where((statement) => ListenerMethod.holdsListen(statement) && !listener!.extra.contains(statement))
        .firstOrNull;
    final isBefore = subscription != null && reported.offset < subscription.offset;
    final moved = ListenerMethod.holdsListen(reported)
        ? <Statement>[reported]
        : <Statement>[
            for (final statement in listener.extra)
              if (!ListenerMethod.holdsListen(statement) &&
                  (subscription == null || (statement.offset < subscription.offset) == isBefore))
                statement,
          ];
    final content = unitResult.content;
    final extension = ServiceExtension(service: owner, unit: unit, content: content);
    final name = extension.freeName(Extraction.nameOf(moved.first));
    if (name == null) return;
    final extraction = Extraction.ofStatements(statements: moved, name: name, content: content);
    if (extraction == null || extraction.hasArguments) return;
    final caller = call.thisOrAncestorOfType<FunctionBody>();
    if (extraction.isAwaited && (caller == null || !caller.isAsynchronous)) return;
    final indent = Indentation.of(content: content, offset: call.offset);
    await builder.addDartFileEdit(file, (builder) {
      if (isBefore) {
        builder.addSimpleInsertion(call.offset, '${extraction.call}\n$indent');
      } else {
        builder.addSimpleInsertion(call.end, '\n$indent${extraction.call}');
      }
      for (final range in _removals(statements: statements, moved: moved)) {
        builder.addDeletion(range);
      }
      extension.addMember(builder: builder, member: extraction.method);
    });
  }

  /// The text to delete for [moved]: each run of moved statements up to the
  /// statement after it, or from the statement before it at the end of the
  /// block.
  static List<SourceRange> _removals({required List<Statement> statements, required List<Statement> moved}) {
    final ranges = <SourceRange>[];
    var index = 0;
    while (index < statements.length) {
      if (!moved.contains(statements[index])) {
        index++;
        continue;
      }
      final first = index;
      while (index < statements.length && moved.contains(statements[index])) {
        index++;
      }
      final last = index - 1;
      if (index < statements.length) {
        ranges.add(SourceRange(statements[first].offset, statements[index].offset - statements[first].offset));
      } else {
        final start = statements[first - 1].end;
        ranges.add(SourceRange(start, statements[last].end - start));
      }
    }
    return ranges;
  }
}

/// The statements that call a method, `listenToNetwork();`.
final class _Calls extends RecursiveAstVisitor<void> {
  final Element target;
  final List<ExpressionStatement> found = <ExpressionStatement>[];
  bool isUsedElsewhere = false;

  _Calls(this.target);

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (node.inDeclarationContext() || node.element != target) return;
    final invocation = node.parent;
    final statement = invocation?.parent;
    if (invocation is MethodInvocation && invocation.methodName == node && statement is ExpressionStatement) {
      found.add(statement);
    } else {
      isUsedElsewhere = true;
    }
  }
}
