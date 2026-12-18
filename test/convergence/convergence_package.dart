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

import 'dart:io';

import 'package:analysis_server_plugin/edit/dart/correction_producer.dart';
import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/diagnostic/diagnostic.dart';
import 'package:analyzer/error/error.dart';
import 'package:analyzer/src/lint/registry.dart';
import 'package:analyzer_plugin/protocol/protocol_common.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:dart_style/dart_style.dart';
import 'package:fiber_lint/fiber_lint.dart';
import 'package:fiber_lint/fixer.dart';
import 'package:fiber_lint/src/fixer/file_fix.dart';
import 'package:fiber_lint/src/fixer/package_fix.dart';
import 'package:fiber_services_lints/fiber_services_lints.dart';
import 'package:path/path.dart' as p;

/// A services package written on disk, that depends on fiber_services
/// from pub.dev, fixed the way `dart run fiber_services:fix` fixes it: pass
/// after pass, the first quick fix of each lint of `commonLints` and
/// `servicesLints` is applied, the fixes that touch each other waiting for
/// the next pass, until a pass finds nothing to fix. The files are then
/// formatted.
///
/// The rules run in this process, from the sources of this package, so the
/// test reads the rules as they are written, not a published plugin.
///
/// ```dart
/// final package = await ConvergencePackage.create();
/// final fixed = await package.fix(<String, String>{'src/clock/clock_service.dart': code});
/// package.delete();
/// ```
final class ConvergencePackage {
  /// The lints the fix command applies: those that are on by default.
  static final List<Lint> lints = <Lint>[
    for (final lint in <Lint>[...commonLints, ...servicesLints])
      if (!lint.isOptIn) lint,
  ];

  /// The root of the package.
  final Directory directory;

  final Map<String, List<FixFactory>> _fixes = <String, List<FixFactory>>{
    for (final lint in lints)
      if (lint.fixes.isNotEmpty) lint.rule.name: lint.fixes,
  };

  final DartFormatter _formatter = DartFormatter(languageVersion: DartFormatter.latestLanguageVersion, pageWidth: 120);

  AnalysisContextCollection? _collection;

  ConvergencePackage._(this.directory);

  /// A new package in a temporary folder, with the `pubspec.yaml` of
  /// `test/convergence/package/` and its dependencies fetched.
  static Future<ConvergencePackage> create() async {
    final directory = Directory.systemTemp.createTempSync('convergence_');
    File(p.join('test', 'convergence', 'package', 'pubspec.yaml')).copySync(p.join(directory.path, 'pubspec.yaml'));
    File(
      p.join(directory.path, 'analysis_options.yaml'),
    ).writeAsStringSync('linter:\n  rules:\n${<String>[for (final lint in lints) '    - ${lint.rule.name}\n'].join()}');
    final get = await Process.run(Platform.resolvedExecutable, <String>[
      'pub',
      'get',
    ], workingDirectory: directory.path);
    if (get.exitCode != 0) throw StateError('pub get failed in ${directory.path}:\n${get.stdout}${get.stderr}');
    for (final lint in lints) {
      Registry.ruleRegistry.registerLintRule(lint.rule);
    }
    return ConvergencePackage._(directory);
  }

  /// Deletes the package.
  Future<void> delete() async {
    await _collection?.dispose();
    directory.deleteSync(recursive: true);
  }

  String get _lib => p.join(directory.path, 'lib');

  /// The diagnostics left in [files], by path relative to `lib/`: the
  /// lints of [lints] and the errors, which a fix must never write.
  Future<Map<String, List<Diagnostic>>> diagnosticsOf(Iterable<String> files) async => <String, List<Diagnostic>>{
    for (final file in files)
      file: <Diagnostic>[
        for (final diagnostic in (await _resolve(file)).diagnostics)
          if (diagnostic.diagnosticCode.type == DiagnosticType.LINT || diagnostic.severity == Severity.error)
            diagnostic,
      ],
  };

  /// [files], by path relative to `lib/`, once fixed and formatted, with the
  /// files the fixes created. The files of an earlier call are removed
  /// first.
  Future<Map<String, String>> fix(Map<String, String> files) async {
    final lib = Directory(_lib);
    if (lib.existsSync()) lib.deleteSync(recursive: true);
    for (final entry in files.entries) {
      File(p.join(_lib, entry.key))
        ..createSync(recursive: true)
        ..writeAsStringSync(entry.value);
    }
    await _collection?.dispose();
    _collection = AnalysisContextCollection(includedPaths: <String>[directory.path]);
    final written = <String>{...files.keys};
    for (var pass = 0; pass < LintFixer.maxPasses; pass++) {
      final fixes = <PackageFix>[];
      for (final file in written.toList()..sort()) {
        final unit = await _resolve(file);
        for (final diagnostic in unit.diagnostics) {
          if (diagnostic.diagnosticCode.type != DiagnosticType.LINT) continue;
          final fix = await _fix(unit: unit, diagnostic: diagnostic);
          if (fix != null) fixes.add(fix);
        }
      }
      if (fixes.isEmpty) break;
      final edited = <String, List<FileFix>>{};
      for (final fix in PackageFix.separate(fixes)) {
        for (final file in fix.files) {
          edited.putIfAbsent(file.path, () => <FileFix>[]).add(file);
        }
      }
      for (final entry in edited.entries) {
        final file = File(entry.key);
        final content = file.existsSync() ? file.readAsStringSync() : '';
        await _change(
          path: entry.key,
          content: FileFix.apply(content: content, fixes: entry.value),
        );
        written.add(p.posix.joinAll(p.split(p.relative(entry.key, from: _lib))));
      }
    }
    final result = <String, String>{};
    for (final file in written.toList()..sort()) {
      final path = p.join(_lib, file);
      final formatted = _formatter.format(File(path).readAsStringSync(), uri: path);
      await _change(path: path, content: formatted);
      result[file] = formatted;
    }
    return result;
  }

  Future<ResolvedUnitResult> _resolve(String file) async {
    final path = p.normalize(p.join(_lib, file));
    final context = _collection!.contextFor(path);
    await context.applyPendingFileChanges();
    return await context.currentSession.getResolvedUnit(path) as ResolvedUnitResult;
  }

  Future<void> _change({required String path, required String content}) async {
    File(path)
      ..createSync(recursive: true)
      ..writeAsStringSync(content);
    final context = _collection!.contextFor(path);
    context.changeFile(path);
    await context.applyPendingFileChanges();
  }

  /// The first fix of [diagnostic] that changes the code, with its edits
  /// in the other files of the package.
  Future<PackageFix?> _fix({required ResolvedUnitResult unit, required Diagnostic diagnostic}) async {
    final factories = _fixes[diagnostic.diagnosticCode.lowerCaseName];
    if (factories == null) return null;
    final library = await unit.session.getResolvedLibraryContaining(unit.path);
    if (library is! ResolvedLibraryResult) return null;
    final code = diagnostic.diagnosticCode.lowerCaseName;
    for (final factory in factories) {
      final producer = factory(
        context: CorrectionProducerContext.createResolved(
          libraryResult: library,
          unitResult: unit,
          applyingBulkFixes: true,
          selectionOffset: diagnostic.offset,
          selectionLength: diagnostic.length,
        ),
      );
      final builder = ChangeBuilder(session: unit.session);
      await producer.compute(builder);
      final own = <SourceEdit>[];
      final others = <FileFix>[];
      for (final fileEdit in builder.sourceChange.edits) {
        if (fileEdit.file == unit.path) {
          own.addAll(fileEdit.edits);
        } else if (p.isWithin(directory.path, fileEdit.file) && fileEdit.edits.isNotEmpty) {
          others.add(FileFix(code: code, path: fileEdit.file, edits: fileEdit.edits));
        }
      }
      final fix = FileFix(code: code, path: unit.path, edits: own);
      if (own.isNotEmpty && fix.changes(unit.content)) return PackageFix(<FileFix>[fix, ...others]);
    }
    return null;
  }
}

/// The cases of `test/convergence/corpus/`: each folder holds `before/`,
/// files of `lib/` written as a developer might, and `after/`, the same
/// files once the fix command reached its fixed point.
abstract final class ConvergenceCorpus {
  /// The folder of the cases.
  static final Directory root = Directory(p.join('test', 'convergence', 'corpus'));

  /// The names of the cases, sorted.
  static List<String> get cases => <String>[
    for (final entity in root.listSync())
      if (entity is Directory) p.basename(entity.path),
  ]..sort();

  /// The files of [folder] of the case [name], by path relative to `lib/`.
  static Map<String, String> filesOf({required String name, required String folder}) {
    final directory = Directory(p.join(root.path, name, folder));
    if (!directory.existsSync()) return const <String, String>{};
    return <String, String>{
      for (final entity in directory.listSync(recursive: true))
        if (entity is File && entity.path.endsWith('.dart'))
          p.posix.joinAll(p.split(p.relative(entity.path, from: directory.path))): entity.readAsStringSync(),
    };
  }

  /// Writes [files] as the `after/` of the case [name], in place of the
  /// files it held.
  static void write({required String name, required Map<String, String> files}) {
    final directory = Directory(p.join(root.path, name, 'after'));
    if (directory.existsSync()) directory.deleteSync(recursive: true);
    for (final entry in files.entries) {
      File(p.join(directory.path, entry.key))
        ..createSync(recursive: true)
        ..writeAsStringSync(entry.value);
    }
  }
}
