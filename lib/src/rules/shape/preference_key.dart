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
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';
import 'package:analyzer/file_system/file_system.dart';
import 'package:fiber_services_lints/src/analysis/services/preference_keys.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';
import 'package:fiber_services_lints/src/analysis/services/service_types.dart';

/// A warning on the key of a preference that the builder cannot check: a
/// key is a string literal, in snake_case, and no other preference of the
/// package has it.
///
/// Every preference of the app is kept in one store, under its key. Two
/// preferences with the same key overwrite each other, and a key read
/// from a constant cannot be checked by the build.
///
/// Bad:
///
/// ```dart
/// const String _key = 'autoSync';
///
/// final PreferenceBoolean _isAutoSyncOn = PreferenceBoolean(key: _key);
/// ```
///
/// Good:
///
/// ```dart
/// final PreferenceBoolean _isAutoSyncOn = PreferenceBoolean(key: 'auto_sync');
/// ```
///
/// A key is snake_case words, `^(init\.)?[a-z][a-z0-9]*(_[a-z0-9]+)*$`: the
/// preferences of `lib/init.dart` may start with `init.`. The quick fix
/// writes a literal key in snake_case, unless another preference already
/// has that key. Changing a key loses the value kept under the old one on
/// each device: choose the key before a version ships.
final class PreferenceKey extends AnalysisRule {
  /// The diagnostic: `{0}` is what is wrong and what to write.
  static const LintCode code = LintCode(
    'preference_key',
    '{0}',
    correctionMessage:
        'A key is a snake_case string literal, unique in the package; changing a key loses the value kept under the '
        'old one.',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  PreferenceKey()
    : super(name: 'preference_key', description: 'The key of a preference is a unique snake_case string literal.');

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(rule: this, context: context));

  /// The `key:` of [node], a call of a preference, or null when it has none.
  static Expression? keyOf(InstanceCreationExpression node) {
    if (!ServiceTypes.isPreference(node.staticType)) return null;
    for (final argument in node.argumentList.arguments) {
      if (argument is NamedArgument && argument.name.lexeme == 'key') return argument.argumentExpression;
    }
    return null;
  }

  /// The folder `lib/` of the package of [file], or null when [file] is in
  /// no package.
  static Folder? libOf(File file) {
    var folder = file.parent;
    while (!folder.getFile('pubspec.yaml').exists) {
      if (folder.isRoot) return null;
      folder = folder.parent;
    }
    return folder.getFolder('lib');
  }
}

/// Reports the keys that break [PreferenceKey].
final class _Visitor extends SimpleAstVisitor<void> {
  final PreferenceKey rule;
  final RuleContext context;

  _Visitor({required this.rule, required this.context});

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    final finder = _CallFinder();
    node.accept(finder);
    if (finder.keys.isEmpty) return;
    final file = context.currentUnit?.file;
    final lib = file == null ? null : PreferenceKey.libOf(file);
    final others = lib == null ? const <PreferenceKeyDeclaration>[] : _othersOf(lib: lib, file: file!);
    final seen = <String, String>{};
    for (final key in finder.keys) {
      if (key is! SimpleStringLiteral) {
        rule.reportAtNode(
          key,
          arguments: <Object>[
            "The key of a preference is a string literal, so the build reads it: write key: '<snake_case>'.",
          ],
        );
        continue;
      }
      final value = key.value;
      if (!PreferenceKeys.form.hasMatch(value)) {
        final snake = PreferenceKeys.snakeCaseOf(value) ?? '<snake_case>';
        rule.reportAtNode(
          key,
          arguments: <Object>[
            "'$value' is not a preference key: write '$snake' (snake_case, with an optional 'init.' prefix).",
          ],
        );
        continue;
      }
      final holder = _holderOf(key);
      final earlier = seen[value];
      final other = earlier == null ? others.where((declared) => declared.key == value).firstOrNull : null;
      if (earlier != null || other != null) {
        final where = earlier != null ? 'this file' : _relative(lib: lib!, path: other!.path);
        rule.reportAtNode(
          key,
          arguments: <Object>[
            "'$value' is already the key of '${earlier ?? other!.holder}' in $where: give each preference its own key.",
          ],
        );
      }
      seen.putIfAbsent(value, () => holder);
    }
  }

  static List<PreferenceKeyDeclaration> _othersOf({required Folder lib, required File file}) =>
      <PreferenceKeyDeclaration>[
        for (final declared in PreferenceKeys.inFolder(lib).keys)
          if (declared.path != file.path) declared,
      ];

  static String _holderOf(Expression key) =>
      key.thisOrAncestorOfType<VariableDeclaration>()?.name.lexeme ??
      key.thisOrAncestorOfType<InstanceCreationExpression>()!.constructorName.type.name.lexeme;

  static String _relative({required Folder lib, required String path}) =>
      'lib/${path.substring(lib.path.length + 1).replaceAll(r'\', '/')}';
}

/// Finds the keys of the preferences created in a file.
final class _CallFinder extends RecursiveAstVisitor<void> {
  final List<Expression> keys = <Expression>[];

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final key = PreferenceKey.keyOf(node);
    if (key != null) keys.add(key);
    super.visitInstanceCreationExpression(node);
  }
}
