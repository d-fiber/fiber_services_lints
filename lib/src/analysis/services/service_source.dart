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

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/element/element.dart';

/// A hand-written file of `lib/` of a services package, read from its
/// `package:` URI, such as `package:services/src/clock/clock_service.dart`.
///
/// The rules about services only read these files: a test or a tool has no
/// service the builder creates, and a generated file, such as
/// `lib/gen/services.g.dart` or the code of a Pigeon interface, is written
/// again at the next build.
///
/// ```dart
/// final source = ServiceSource.of(unit);
/// source?.fileName; // 'clock_service.dart'
/// source?.isInSrc; // true
/// source?.isInModels; // false
/// ```
final class ServiceSource {
  /// The `package:` URI of the file.
  final Uri uri;

  const ServiceSource._(this.uri);

  /// The file of [unit], or null when it is not a hand-written file of
  /// `lib/`.
  static ServiceSource? of(CompilationUnit unit) {
    final uri = unit.declaredFragment?.source.uri;
    if (uri == null || !_isHandWritten(uri)) return null;
    return ServiceSource._(uri);
  }

  /// The name of the file, such as `clock_service.dart`.
  String get fileName => uri.pathSegments.last;

  /// Whether the file is in `lib/src/`.
  bool get isInSrc => _isIn('src');

  /// Whether the file is `lib/init.dart`, whose `@Initialize()` functions
  /// run before any service exists.
  bool get isInitFile => uri.pathSegments.length == 2 && fileName == 'init.dart';

  /// Whether the file is in `lib/models/`, where a services package keeps
  /// what is not a service: its models, enums, ids, errors and events.
  bool get isInModels => _isIn('models');

  /// Whether [element] is declared in a hand-written file of the same
  /// package, so a rule can ask to move it: a type of another package, or
  /// of a generated file, stays where it is.
  bool isOwnHandWritten(Element element) {
    final declared = element.firstFragment.libraryFragment?.source.uri;
    return declared != null && _isHandWritten(declared) && declared.pathSegments.first == uri.pathSegments.first;
  }

  /// Whether [element] is declared in a hand-written file of `lib/src/` of
  /// the same package.
  bool isOwnSource(Element element) {
    final declared = element.firstFragment.libraryFragment?.source.uri;
    return declared != null && isOwnHandWritten(element) && declared.pathSegments[1] == 'src';
  }

  /// Whether [element] is declared in this file.
  bool declares(Element element) => element.firstFragment.libraryFragment?.source.uri == uri;

  bool _isIn(String folder) => uri.pathSegments.length > 2 && uri.pathSegments[1] == folder;

  static bool _isHandWritten(Uri uri) {
    if (!uri.isScheme('package') || uri.pathSegments.length < 2) return false;
    final name = uri.pathSegments.last;
    final isGenerated =
        name.endsWith('.g.dart') ||
        name.endsWith('.freezed.dart') ||
        (uri.pathSegments.length > 2 && uri.pathSegments[1] == 'gen');
    return !isGenerated;
  }
}
