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

import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/file_system/file_system.dart';

/// The library of a services package that the app imports, named after the
/// package: `lib/services.dart` for the package `services`.
///
/// It exports the contracts the app reads, each with `show`, and the models
/// they name:
///
/// ```dart
/// export 'package:services/gen/services.g.dart';
/// export 'package:services/models/tasks/task.dart';
/// export 'package:services/src/tasks/task_service.dart' show TaskService;
/// ```
final class PackageBarrel {
  /// The file of the library.
  final File file;

  /// The `package:` URI of the library, such as
  /// `package:services/services.dart`.
  final Uri uri;

  /// Its export directives, read without being resolved.
  final List<ExportDirective> exports;

  const PackageBarrel._({required this.file, required this.uri, required this.exports});

  /// The library of the package [context] analyzes a file of, or null when
  /// the package has none.
  static PackageBarrel? of({required RuleContext context, required Uri fileUri}) {
    final root = context.package?.root;
    return root == null ? null : inFolder(root: root, fileUri: fileUri);
  }

  /// The library of the package of the file [path], found from the folder
  /// of its `pubspec.yaml`, or null when the package has none.
  static PackageBarrel? ofFile({required ResourceProvider files, required String path, required Uri fileUri}) {
    var folder = files.getFile(path).parent;
    while (!folder.getFile('pubspec.yaml').exists) {
      if (folder.isRoot) return null;
      folder = folder.parent;
    }
    return inFolder(root: folder, fileUri: fileUri);
  }

  /// The library of the package whose root is [root], for its file
  /// [fileUri], or null when the package has none.
  static PackageBarrel? inFolder({required Folder root, required Uri fileUri}) {
    if (!fileUri.isScheme('package')) return null;
    final name = fileUri.pathSegments.first;
    final file = root.getFolder('lib').getFile('$name.dart');
    if (!file.exists) return null;
    try {
      final unit = parseString(content: file.readAsStringSync(), throwIfDiagnostics: false).unit;
      return PackageBarrel._(
        file: file,
        uri: Uri.parse('package:$name/$name.dart'),
        exports: <ExportDirective>[
          for (final directive in unit.directives)
            if (directive is ExportDirective) directive,
        ],
      );
    } on FileSystemException {
      return null;
    }
  }

  /// Whether [uri] is the URI of the library of its package.
  static bool isBarrel(Uri uri) =>
      uri.isScheme('package') &&
      uri.pathSegments.length == 2 &&
      uri.pathSegments.last == '${uri.pathSegments.first}.dart';

  /// Whether the library exports [name], declared in the file [declaredIn].
  bool isExported({required String name, required Uri declaredIn}) => exportOf(declaredIn).any((directive) {
    final shown = namesOf<ShowCombinator>(directive);
    final hidden = namesOf<HideCombinator>(directive);
    return (shown == null || shown.contains(name)) && !(hidden?.contains(name) ?? false);
  });

  /// The export directives of [declaredIn].
  List<ExportDirective> exportOf(Uri declaredIn) => <ExportDirective>[
    for (final directive in exports)
      if (_uriOf(directive) == declaredIn) directive,
  ];

  /// The names of the combinators [T] of [directive], or null when it has
  /// none.
  static List<String>? namesOf<T extends Combinator>(NamespaceDirective directive) {
    final combinators = directive.combinators.whereType<T>().toList();
    if (combinators.isEmpty) return null;
    return <String>[
      for (final combinator in combinators)
        for (final name in switch (combinator) {
          ShowCombinator(:final shownNames) => shownNames,
          HideCombinator(:final hiddenNames) => hiddenNames,
        })
          name.name,
    ];
  }

  Uri? _uriOf(ExportDirective directive) {
    final text = directive.uri.stringValue;
    return text == null ? null : uri.resolve(text);
  }
}
