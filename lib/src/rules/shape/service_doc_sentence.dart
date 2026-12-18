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

import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';
import 'package:fiber_services_lints/src/analysis/services/contract_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on the doc comment of a member of a contract whose last
/// sentence does not end with a period: the doc of a contract is what the
/// app reads in its editor, and a sentence cut short reads as one whose
/// end was lost.
///
/// Bad:
///
/// ```dart
/// abstract interface class LocationService {
///   /// When [position] was reported
///   Observable<DateTime?> get reportedAt;
/// }
/// ```
///
/// Good:
///
/// ```dart
/// abstract interface class LocationService {
///   /// When [position] was reported.
///   Observable<DateTime?> get reportedAt;
/// }
/// ```
///
/// The last line of text outside a code block is read. It ends with `.`,
/// `!` or `?`, or with `:` before a code block, a closing bracket or quote
/// after it left aside. The quick fix adds the period.
final class ServiceDocSentence extends AnalysisRule {
  /// The diagnostic: `{0}` is the member, `{1}` the contract.
  static const LintCode code = LintCode(
    'service_doc_sentence',
    "The doc of '{0}' of '{1}' does not end its last sentence with a period.",
    correctionMessage: 'End it with a period.',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServiceDocSentence()
    : super(name: 'service_doc_sentence', description: 'The doc of a member of a contract ends with a period.');

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));

  /// The lines of the docs of the members of the contracts of [unit] that
  /// end without a period, with their member and contract.
  static List<UnfinishedDoc> inUnit(CompilationUnit unit) => <UnfinishedDoc>[
    if (ServiceSource.of(unit) != null)
      for (final contract in ContractDeclaration.inUnit(unit))
        for (final member in contract.members)
          if (_unfinishedLineOf(member.documentationComment) case final Token line)
            UnfinishedDoc(
              line: line,
              member: ContractDeclaration.namesOf(member).firstOrNull?.lexeme ?? 'member',
              contract: contract.name.lexeme,
            ),
  ];

  /// The last line of text of [comment] outside a code block, when it does
  /// not end a sentence.
  static Token? _unfinishedLineOf(Comment? comment) {
    if (comment == null) return null;
    Token? last;
    var isInCode = false;
    var isCodeAfter = false;
    for (final line in comment.tokens) {
      final text = textOf(line);
      if (text.trimLeft().startsWith('```')) {
        isInCode = !isInCode;
        if (last != null) isCodeAfter = true;
        continue;
      }
      if (isInCode || text.trim().isEmpty) continue;
      last = line;
      isCodeAfter = false;
    }
    if (last == null) return null;
    final end = textOf(last).trimRight().replaceFirst(RegExp(r'''[)\]"'`*_]+$'''), '');
    final isFinished =
        end.endsWith('.') || end.endsWith('!') || end.endsWith('?') || (isCodeAfter && end.endsWith(':'));
    return isFinished ? null : last;
  }

  /// The text of a line of a doc comment, without its `///`.
  static String textOf(Token line) => line.lexeme.replaceFirst(RegExp(r'^///\s?'), '');
}

/// A line of a doc comment of a contract that ends without a period.
final class UnfinishedDoc {
  /// The line, `/// When [position] was reported`.
  final Token line;

  /// The member the doc is on.
  final String member;

  /// The contract.
  final String contract;

  /// The [line] of the doc of [member] of [contract].
  const UnfinishedDoc({required this.line, required this.member, required this.contract});

  /// Where the text of the line ends, without the spaces after it.
  int get end => line.offset + line.lexeme.trimRight().length;
}

/// Reports the docs that break [ServiceDocSentence].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceDocSentence rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    for (final doc in ServiceDocSentence.inUnit(node)) {
      rule.reportAtOffset(doc.line.offset, doc.end - doc.line.offset, arguments: <Object>[doc.member, doc.contract]);
    }
  }
}
