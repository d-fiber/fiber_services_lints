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
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';
import 'package:fiber_services_lints/src/analysis/layout/member_source.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_extension.dart';
import 'package:fiber_services_lints/src/analysis/services/subscription_field.dart';

/// The quick fix of `service_stream_subscription_field` on a field: renames
/// it `_<what>Sub` with its uses, makes it nullable, drops `late` and
/// `final`, and moves it to the bottom of the class.
///
/// ```dart
/// late StreamSubscription<NetworkState> _networkChanges;
///
/// // becomes, at the bottom of the class
///
/// StreamSubscription<NetworkState>? _networkSub;
/// ```
///
/// A declaration of several fields is left alone.
final class FixSubscriptionField extends ResolvedCorrectionProducer {
  /// The fix kind.
  static const kind = FixKind(
    'fiber.fix.fixSubscriptionField',
    DartFixKindPriority.standard,
    "Declare it 'StreamSubscription<T>? _<what>Sub' at the bottom of the class",
  );

  /// The fix for the diagnostic of [context].
  FixSubscriptionField({required super.context});

  @override
  CorrectionApplicability get applicability => CorrectionApplicability.singleLocation;

  @override
  FixKind get fixKind => kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final variable = node.thisOrAncestorOfType<VariableDeclaration>();
    final declaration = node.thisOrAncestorOfType<ClassDeclaration>();
    final service = declaration == null ? null : ServiceDeclaration.of(declaration);
    final body = declaration?.body;
    if (variable == null || service == null || body is! BlockClassBody) return;
    final unit = unitResult.unit;
    final field = SubscriptionField.of(
      service: service,
      unit: unit,
    ).where((entry) => entry.variable == variable).firstOrNull;
    final element = variable.declaredFragment?.element;
    if (field == null || element == null || field.declaration.fields.variables.length != 1) return;
    final content = unitResult.content;
    final name = field.expectedName == variable.name.lexeme
        ? field.expectedName
        : ServiceExtension(service: service, unit: unit, content: content).freeName(field.expectedName);
    final type = field.declaration.fields.type;
    final typeText = type == null ? element.type.getDisplayString() : type.toSource();
    final nullable = typeText.endsWith('?') ? typeText : '$typeText?';
    final source = MemberSource(content);
    final declarationStart = field.declaration.firstTokenAfterCommentAndMetadata.offset;
    final comment = content.substring(source.startOf(field.declaration), declarationStart);
    final text = '$comment$nullable $name;';
    final uses = _Uses(element);
    unit.accept(uses);
    final members = body.members;
    final index = members.indexOf(field.declaration);
    final isLast = members.skip(index + 1).every((member) => member is FieldDeclaration && _isSubscription(member));
    await builder.addDartFileEdit(file, (builder) {
      final isMadeNullable = !typeText.endsWith('?');
      for (final use in uses.found) {
        final operator = isMadeNullable ? _plainAccessAfter(use) : null;
        builder.addSimpleReplacement(SourceRange(use.offset, use.length), name);
        if (operator != null) {
          builder.addSimpleReplacement(SourceRange(operator.offset, operator.length), '?.');
          final arrow = _futureArrowOf(use.parent);
          if (arrow != null) {
            builder.addSimpleInsertion(arrow.functionDefinition.offset, 'async ');
          }
        }
      }
      if (isLast) {
        builder.addSimpleReplacement(
          SourceRange(declarationStart, field.declaration.end - declarationStart),
          '$nullable $name;',
        );
        return;
      }
      final start = index > 0 ? members[index - 1].end : source.startOf(field.declaration);
      final end = index > 0 ? field.declaration.end : source.startOf(members[index + 1]);
      builder.addDeletion(SourceRange(start, end - start));
      builder.addSimpleInsertion(body.rightBracket.offset, '\n$text\n');
    });
  }

  /// The `.` of `_xSub.cancel()`, which becomes `?.` once the field is
  /// nullable, or null when [use] is not read that way.
  static Token? _plainAccessAfter(SimpleIdentifier use) {
    final parent = use.parent;
    final operator = switch (parent) {
      MethodInvocation(:final target, :final operator) when target == use => operator,
      PropertyAccess(:final target, :final operator) when target == use => operator,
      PrefixedIdentifier(:final prefix, :final period) when prefix == use => period,
      _ => null,
    };
    return operator?.type == TokenType.PERIOD ? operator : null;
  }

  /// The arrow body that returns [access] as a non-nullable `Future`, which
  /// becomes `async` so that `_xSub?.cancel()` still fits it.
  static ExpressionFunctionBody? _futureArrowOf(AstNode? access) {
    final body = access?.parent;
    if (body is! ExpressionFunctionBody || body.isAsynchronous || body.expression != access) return null;
    final returned = switch (body.parent) {
      MethodDeclaration(:final returnType) => returnType,
      FunctionExpression(:final parent) when parent is FunctionDeclaration => parent.returnType,
      _ => null,
    };
    final type = returned?.type;
    final isFuture = type != null && type.isDartAsyncFuture && returned?.question == null;
    return isFuture ? body : null;
  }

  static bool _isSubscription(FieldDeclaration member) => member.fields.variables.every((variable) {
    final type = variable.declaredFragment?.element.type;
    return type != null && type.element?.name == 'StreamSubscription';
  });
}

/// The uses of a field in a file, read and written.
final class _Uses extends RecursiveAstVisitor<void> {
  final Element target;
  final List<SimpleIdentifier> found = <SimpleIdentifier>[];

  _Uses(this.target);

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (node.inDeclarationContext()) return;
    final parent = node.parent;
    final written = parent is AssignmentExpression && parent.leftHandSide == node ? parent.writeElement : null;
    final element = written ?? node.element;
    final variable = element is PropertyAccessorElement ? element.variable : element;
    if (variable == target) {
      found.add(node);
    }
  }
}
