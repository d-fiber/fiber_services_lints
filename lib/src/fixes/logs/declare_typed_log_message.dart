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
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';
import 'package:fiber_lint/rule_kit.dart';
import 'package:fiber_services_lints/src/analysis/logs/log_groups.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_names.dart';
import 'package:fiber_services_lints/src/analysis/text/letter_case.dart';
import 'package:fiber_services_lints/src/fixes/logs/log_message_name.dart';
import 'package:fiber_services_lints/src/fixes/logs/raw_log_message.dart';

/// The quick fix of `typed_log_messages_only`: declares the text as a
/// typed message of the group of the file, and calls it.
///
/// ```dart
/// log.info(message: 'Paying $amountCents cents for ${_cart.lines.length} lines.');
///
/// // becomes
///
/// @Log(tag: 'payment')
/// abstract final class PaymentLogs {
///   @InfoLog('Paying {amountCents} cents for {lineCount} lines.')
///   void paying({required int amountCents, required int lineCount});
/// }
///
/// log.payment.paying(amountCents: amountCents, lineCount: _cart.lines.length);
/// ```
///
/// A value the text shows becomes a parameter named after its variable,
/// its last getter past `value`, or what a method is called on:
/// `lineCount` for `_cart.lines.length`, `winnerId` for `winner.id`, and
/// the enum itself for `reason.name`. A value of a type a log message
/// cannot take, such as a `Uri`, is given as its `toString()`. The method
/// is named after the words of the text before its first value or
/// punctuation, at most three, `paymentCancelled` for 'Payment cancelled.',
/// with the next ones while the name is taken. A constant given as `tag:`
/// that nothing else reads is removed with it. Without a group, the fix
/// writes one before the contract, named after the service, with its
/// `part`. `dart run fiber_services:build` then writes the message.
final class DeclareTypedLogMessage extends SingleLocationFix with FileEdits {
  /// The fix kind.
  static const kind = FixKind(
    'fiber.fix.declareTypedLogMessage',
    DartFixKindPriority.standard,
    'Declare it as a typed log message',
  );

  /// The types a parameter of a log message takes, nullable or in a `List`.

  /// The fix for the diagnostic of [context].
  DeclareTypedLogMessage({required super.context}) : super(fixKind: kind);

  @override
  List<TextEdit> get edits {
    final invocation = node.thisOrAncestorOfType<MethodInvocation>();
    final call = invocation == null ? null : RawLogCall.of(invocation, isUnresolvedStaticKept: true);
    final annotation = call?.annotation;
    if (invocation == null || call == null || annotation == null) return const <TextEdit>[];
    final receiver = call.isStatic ? _logOf(invocation) : invocation.target?.toSource();
    final message = RawLogMessage.of(invocation);
    if (receiver == null || message == null) return const <TextEdit>[];
    final unit = unitResult.unit;
    final group = LogGroups.of(unit).firstOrNull;
    final getter = group == null ? null : _getterOf(group);
    final service = ServiceDeclaration.inUnit(unit).firstOrNull;
    final anchor = LogGroups.anchorOf(unit);
    if (group != null && getter == null) return const <TextEdit>[];
    if (group == null && (service == null || anchor == null)) return const <TextEdit>[];
    final taken = <String>[
      if (group != null)
        for (final member in group.body is BlockClassBody ? (group.body as BlockClassBody).members : <ClassMember>[])
          if (member is MethodDeclaration) member.name.lexeme,
    ];
    final name = LogMessageName.of(words: message.words, leading: message.leadingWords, taken: taken);
    final declaration =
        '  @$annotation(${_literalOf(message.template)})\n'
        '  void $name(${message.parameters});';
    final base = service == null ? '' : _baseOf(service);
    final tag = LetterCase.snakeCaseOf(base);
    final groupGetter = getter ?? _camelOf(tag);
    final replacement = '$receiver.$groupGetter.$name(${message.arguments})';
    final unusedTag = _unusedTagOf(invocation);
    final rewrite = Replacement(range: SourceRange(invocation.offset, invocation.length), text: replacement);
    final kept = <TextEdit>[rewrite, if (unusedTag != null) Deletion(unusedTag)];
    if (group != null) {
      final body = group.body;
      if (body is! BlockClassBody) return kept;
      return <TextEdit>[...kept, Insertion(offset: body.rightBracket.offset, text: '\n$declaration\n')];
    }
    return <TextEdit>[
      ...kept,
      Insertion(
        offset: anchor!.offset,
        text: "@${LogGroups.annotation}(tag: '$tag')\nabstract final class ${base}Logs {\n$declaration\n}\n\n",
      ),
      if (!_hasLogPart(unit)) _partInsertion(unit),
    ];
  }

  /// The insertion of the part fiber_log writes for the file of [unit].
  Insertion _partInsertion(CompilationUnit unit) {
    final part = "part '${_partPathOf(unitResult.uri)}';";
    final directives = unit.directives;
    return directives.isEmpty
        ? Insertion(offset: unit.declarations.first.offset, text: '$part\n\n')
        : Insertion(offset: directives.last.end, text: '\n\n$part');
  }

  /// The lines of the constant given as the `tag:` of [invocation], such as
  /// `const LogTag _paymentTag = LogTag('payment');`, when nothing else in
  /// the file reads it, or null.
  SourceRange? _unusedTagOf(MethodInvocation invocation) {
    final tag = invocation.argumentList.arguments
        .whereType<NamedArgument>()
        .where((argument) => argument.name.lexeme == 'tag')
        .firstOrNull
        ?.argumentExpression;
    final element = tag is Identifier ? tag.element : null;
    final variable = element is PropertyAccessorElement ? element.variable : element;
    if (variable is! VariableElement) return null;
    final unit = unitResult.unit;
    final reads = _Reads(variable);
    unit.accept(reads);
    if (reads.count != 1) return null;
    for (final declaration in unit.declarations) {
      final declared = switch (declaration) {
        TopLevelVariableDeclaration(:final variables) => <AstNode>[declaration, variables],
        ClassDeclaration(:final body) when body is BlockClassBody => <AstNode>[
          for (final member in body.members)
            if (member is FieldDeclaration) ...<AstNode>[member, member.fields],
        ],
        _ => const <AstNode>[],
      };
      for (var index = 0; index < declared.length; index += 2) {
        final list = declared[index + 1] as VariableDeclarationList;
        if (list.variables.length == 1 && list.variables.single.declaredFragment?.element == variable) {
          return _linesOf(declared[index]);
        }
      }
    }
    return null;
  }

  /// [node] with its line and the blank line above it.
  SourceRange _linesOf(AstNode node) {
    final content = unitResult.content;
    var start = content.lastIndexOf('\n', node.offset - 1) + 1;
    if (start >= 2 && content.substring(start - 2, start) == '\n\n') start--;
    final end = content.indexOf('\n', node.end);
    return SourceRange(start, (end < 0 ? content.length : end + 1) - start);
  }

  /// The `log` a static call of `Log` is written with: the one of the
  /// service, inside the service or its extension.
  String? _logOf(MethodInvocation invocation) {
    final services = ServiceDeclaration.inUnit(unitResult.unit).map<Element>((service) => service.element).toList();
    final container = invocation.thisOrAncestorMatching(
      (entry) => entry is ClassDeclaration || entry is ExtensionDeclaration,
    );
    final Element? owner = switch (container) {
      ClassDeclaration(:final declaredFragment) => declaredFragment?.element,
      ExtensionDeclaration(:final onClause) => onClause?.extendedType.type?.element,
      _ => null,
    };
    return owner != null && services.contains(owner) ? 'log' : null;
  }

  static String? _getterOf(ClassDeclaration group) {
    for (final meta in group.metadata) {
      if (!LogGroups.isGroup(meta)) continue;
      String? tag;
      String? name;
      for (final argument in meta.arguments?.arguments ?? const <Argument>[]) {
        if (argument is! NamedArgument) continue;
        final value = argument.argumentExpression;
        if (value is! SimpleStringLiteral) return null;
        if (argument.name.lexeme == 'tag') tag = value.value;
        if (argument.name.lexeme == 'name') name = value.value;
      }
      return name ?? (tag == null ? null : _camelOf(tag));
    }
    return null;
  }

  static String _baseOf(ServiceDeclaration service) {
    final owner = service.contract?.name ?? service.name.lexeme;
    return owner.endsWith(ServiceNames.suffix) ? owner.substring(0, owner.length - ServiceNames.suffix.length) : owner;
  }

  static String _camelOf(String tag) {
    final words = tag.split('_').where((word) => word.isNotEmpty).toList();
    if (words.isEmpty) return tag;
    return <String>[
      words.first,
      for (final word in words.skip(1)) '${word[0].toUpperCase()}${word.substring(1)}',
    ].join();
  }

  static String _literalOf(String text) =>
      "'${text.replaceAll(r'\', r'\\').replaceAll("'", r"\'").replaceAll(r'$', r'\$').replaceAll('\n', r'\n')}'";

  static bool _hasLogPart(CompilationUnit unit) =>
      unit.directives.whereType<PartDirective>().any((part) => part.uri.stringValue?.contains('gen/log/') ?? false);

  /// The path of the part fiber_log writes for the file of [uri], from it:
  /// `../../gen/log/cloud/sync_service.g.dart` for `lib/src/cloud/sync_service.dart`.
  static String _partPathOf(Uri uri) {
    final segments = uri.pathSegments;
    final inSrc = segments.skip(2).toList();
    final file = inSrc.removeLast().replaceFirst(RegExp(r'\.dart$'), '.g.dart');
    return '${'../' * (segments.length - 2)}gen/log/${<String>[...inSrc, file].join('/')}';
  }
}

/// Counts the reads of a variable.
final class _Reads extends RecursiveAstVisitor<void> {
  final VariableElement variable;
  int count = 0;

  _Reads(this.variable);

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    final element = node.element;
    final read = element is PropertyAccessorElement ? element.variable : element;
    if (!node.inDeclarationContext() && read == variable) count++;
  }
}
