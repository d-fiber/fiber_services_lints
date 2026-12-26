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

/// The messages waiting to be sent.
abstract interface class MessageService {
  /// The number of messages waiting.
  Observable<int> get pending;
}

@Service()
final class MessageServiceImpl extends ServiceImpl implements MessageService {
  final ObservableInt _pending = ObservableInt(value: 0);
  final StreamController<int> _messages = StreamController<int>.broadcast();
  StreamSubscription<DeviceNetwork>? _networkSub;
  StreamSubscription<int>? _pendingSub;

  @override
  Observable<int> get pending => _pending.observable();

  @override
  Future<void> initialize() async => listenToNetwork();
}

extension on MessageServiceImpl {
  void listenToNetwork() {
    _networkSub?.cancel();
    _networkSub = null;

    _networkSub = daemon.network.stream.listen(onNetwork);
  }

  void onNetwork(DeviceNetwork network) {
    _pendingSub?.cancel();
    _pendingSub = null;
    if (!network.isOnline) return;
    listenToMessages();
  }

  void listenToMessages() => _pendingSub = _messages.stream.listen(onMessages);

  void onMessages(int count) => _pending.value = count;
}
