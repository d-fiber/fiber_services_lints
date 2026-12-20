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

/// The names the build of fiber_services gives the jobs of a file under the
/// `jobs` of its service, so that a rule or a fix writes the same:
/// `jobs.backup.uploadBackup` for `UploadBackup` of
/// `lib/src/backup/backup_service.dart`.
abstract final class JobMembers {
  /// The members of `JobsWriter` a service reads as `jobs.<member>`, and
  /// as `Jobs.<member>` before fiber_services 4.
  static const List<String> writerMembers = <String>[
    'attempts',
    'byId',
    'byKey',
    'cancel',
    'cancelled',
    'done',
    'failed',
    'isPaused',
    'ofState',
    'pause',
    'pending',
    'resume',
    'retry',
    'running',
  ];

  /// The getters under `jobs` that lead from a service of the file [uri]
  /// to its jobs: its folders below `lib/`, a first `src` skipped, in
  /// lowerCamelCase.
  static List<String> foldersOf(Uri uri) {
    final segments = uri.pathSegments;
    if (segments.length < 2) return const <String>[];
    final folders = segments.sublist(1, segments.length - 1);
    final kept = folders.isNotEmpty && folders.first == 'src' ? folders.sublist(1) : folders;
    return <String>[for (final folder in kept) camelCase(folder)];
  }

  /// The member of the job class [className] under `jobs`: `uploadBackup`
  /// for `UploadBackup`.
  static String memberOf(String className) =>
      className.isEmpty ? className : '${className[0].toLowerCase()}${className.substring(1)}';

  /// [text] in lowerCamelCase, its words split on `_`, `-` and the capitals
  /// of camelCase: `shop_cart` gives `shopCart`.
  static String camelCase(String text) {
    final words = text
        .replaceAllMapped(RegExp('([a-z0-9])([A-Z])'), (match) => '${match[1]}_${match[2]}')
        .split(RegExp('[_-]+'))
        .where((word) => word.isNotEmpty)
        .map((word) => word.toLowerCase())
        .toList();
    if (words.isEmpty) return '';
    return words.first + words.skip(1).map((word) => word[0].toUpperCase() + word.substring(1)).join();
  }
}
