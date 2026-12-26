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

import 'services_rule_test_base.dart';

/// A file of a service that subscribes to streams, for the tests of the
/// rules of the streams: a `SyncServiceImpl` with two observables to listen
/// to, `_network` and `_user`.
abstract final class StreamServiceFile {
  /// The types of `dart:async` a file may name, which import it.
  static final RegExp _async = RegExp(r'\b(StreamSubscription|StreamController|Timer|FutureOr|Completer)\b');

  /// Where the file is written.
  static const String path = 'src/sync/sync_service.dart';

  /// The file of [members], the body of `SyncServiceImpl`, and of
  /// [extension], the body of its extension, which is left out when null.
  static String of({required String members, String? extension}) =>
      "${'$members${extension ?? ''}'.contains(_async) ? "import 'dart:async';\n\n" : ''}"
      '${ServicesRuleTest.import}'
      'abstract interface class SyncService {}\n'
      '\n'
      '@Service()\n'
      'final class SyncServiceImpl extends ServiceImpl implements SyncService {\n'
      '  final ObservableBoolean _network = ObservableBoolean();\n'
      '  final ObservableBoolean _user = ObservableBoolean();\n'
      '\n'
      '$members'
      '}\n'
      '${extension == null ? '' : '\nextension on SyncServiceImpl {\n$extension}\n'}';
}
