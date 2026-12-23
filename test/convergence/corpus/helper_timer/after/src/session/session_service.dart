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

import 'dart:async';

import 'package:fiber_services/fiber_services.dart';

final PreferenceStringOrNull _token = PreferenceStringOrNull(key: 'session_token');

/// Keeps the session of the user until it expires.
abstract interface class SessionService {
  /// The token of the session, or null when signed out.
  Observable<String?> get token;

  /// Starts a session with [issued], which expires after [lifetime].
  Future<void> start({required String issued, required Duration lifetime});
}

@Service()
final class SessionServiceImpl extends ServiceImpl implements SessionService {
  @override
  Observable<String?> get token => _token.observable();

  @override
  Future<void> start({required String issued, required Duration lifetime}) async {
    cancelExpiryTimer();
    createExpiryTimer(lifetime);
    await saveToken(issued);
  }

  Timer? _expiryTimer;
}

extension on SessionServiceImpl {
  void cancelExpiryTimer() {
    _expiryTimer?.cancel();
    _expiryTimer = null;
  }

  void createExpiryTimer(Duration lifetime) => _expiryTimer = Timer(lifetime, expire);

  void expire() => unawaited(_token.set(null));

  Future<bool> saveToken(String value) => _token.set(value);
}
