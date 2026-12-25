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

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/file_system/file_system.dart';
import 'package:fiber_services_lints/src/analysis/text/letter_case.dart';

/// The keys of the preferences of a services package, read from the text
/// of every hand-written file of its `lib/`, so that a rule sees the keys
/// of the files it does not analyze.
///
/// The files are parsed, not resolved: a preference is a call of a class
/// whose name starts with `Preference`, with a `key:` argument. The keys of
/// a file are read again only when the file changed.
///
/// ```dart
/// final keys = PreferenceKeys.inFolder(lib);
/// keys.declarationsOf('show_done'); // [PreferenceKeyDeclaration(_isDoneShown, …/task_service.dart)]
/// ```
final class PreferenceKeys {
  /// What a preference key is: snake_case words, with an optional `init.`
  /// prefix for the preferences of `lib/init.dart`.
  static final RegExp form = RegExp(r'^(init\.)?[a-z][a-z0-9]*(_[a-z0-9]+)*$');

  /// The prefix of the keys of the preferences of `lib/init.dart`.
  static const String initPrefix = 'init.';

  static final Map<String, _FileKeys> _cache = <String, _FileKeys>{};

  /// The keys found, in the order of the files and of the text.
  final List<PreferenceKeyDeclaration> keys;

  const PreferenceKeys._(this.keys);

  /// The keys of the hand-written files of [lib].
  static PreferenceKeys inFolder(Folder lib) =>
      PreferenceKeys._(<PreferenceKeyDeclaration>[for (final file in _dartFilesOf(lib)) ..._keysOf(file)]);

  /// The declarations of [key].
  List<PreferenceKeyDeclaration> declarationsOf(String key) => <PreferenceKeyDeclaration>[
    for (final declared in keys)
      if (declared.key == key) declared,
  ];

  /// The key [written] in the form of [form], or null when it has no
  /// letter to start with: `autoSync` gives `auto_sync`, `Sync count`
  /// gives `sync_count`, `init.firstLaunch` gives `init.first_launch`.
  static String? snakeCaseOf(String written) {
    final isInit = written.startsWith(initPrefix);
    final body = isInit ? written.substring(initPrefix.length) : written;
    final words = LetterCase.snakeCaseOf(body.replaceAll(RegExp('[^A-Za-z0-9]+'), '_'))
        .split('_')
        .where((word) => word.isNotEmpty)
        .join('_');
    final key = '${isInit ? initPrefix : ''}$words';
    return form.hasMatch(key) ? key : null;
  }

  /// Whether [name] is the name of a class of preferences of fiber_services,
  /// read from the text alone.
  static bool isPreferenceName(String name) => RegExp(r'^Preference[A-Z]\w*$').hasMatch(name);

  static Iterable<File> _dartFilesOf(Folder folder) sync* {
    for (final child in folder.getChildren()) {
      if (child is Folder) {
        if (child.shortName == 'gen') continue;
        yield* _dartFilesOf(child);
      } else if (child is File && _isHandWritten(child.shortName)) {
        yield child;
      }
    }
  }

  static bool _isHandWritten(String name) =>
      name.endsWith('.dart') && !name.endsWith('.g.dart') && !name.endsWith('.freezed.dart');

  static List<PreferenceKeyDeclaration> _keysOf(File file) {
    final int stamp;
    final String content;
    try {
      stamp = file.modificationStamp;
      final cached = _cache[file.path];
      if (cached != null && cached.stamp == stamp) return cached.keys;
      content = file.readAsStringSync();
    } on FileSystemException {
      return const <PreferenceKeyDeclaration>[];
    }
    final unit = parseString(content: content, throwIfDiagnostics: false).unit;
    final finder = _KeyFinder(file.path);
    unit.accept(finder);
    _cache[file.path] = _FileKeys(stamp: stamp, keys: finder.found);
    return finder.found;
  }
}

/// A key of a preference, written in a file of the package.
final class PreferenceKeyDeclaration {
  /// The key.
  final String key;

  /// The variable the preference is kept in, or the class of the
  /// preference when it is not kept in a variable.
  final String holder;

  /// The absolute path of the file.
  final String path;

  /// Where the key is written in the file.
  final int offset;

  /// The [key] of the preference [holder] at [offset] of [path].
  const PreferenceKeyDeclaration({required this.key, required this.holder, required this.path, required this.offset});
}

final class _FileKeys {
  final int stamp;
  final List<PreferenceKeyDeclaration> keys;

  const _FileKeys({required this.stamp, required this.keys});
}

/// Finds the literal keys of the preferences of a parsed file.
final class _KeyFinder extends RecursiveAstVisitor<void> {
  final String path;
  final List<PreferenceKeyDeclaration> found = <PreferenceKeyDeclaration>[];

  _KeyFinder(this.path);

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    _add(name: node.constructorName.type.name.lexeme, arguments: node.argumentList, node: node);
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.target == null) _add(name: node.methodName.name, arguments: node.argumentList, node: node);
    super.visitMethodInvocation(node);
  }

  void _add({required String name, required ArgumentList arguments, required AstNode node}) {
    if (!PreferenceKeys.isPreferenceName(name)) return;
    for (final argument in arguments.arguments) {
      if (argument is! NamedArgument || argument.name.lexeme != 'key') continue;
      final value = argument.argumentExpression;
      if (value is! SimpleStringLiteral) continue;
      final variable = node.thisOrAncestorOfType<VariableDeclaration>();
      found.add(
        PreferenceKeyDeclaration(
          key: value.value,
          holder: variable?.name.lexeme ?? name,
          path: path,
          offset: value.offset,
        ),
      );
    }
  }
}
