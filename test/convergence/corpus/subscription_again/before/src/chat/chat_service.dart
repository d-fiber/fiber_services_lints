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

/// The unread messages of the open room.
abstract interface class ChatService {
  /// How many messages of the open room are unread.
  Observable<int> get unread;

  /// Opens a room, whose unread messages [unread] then counts.
  void open(String room);
}

@Service()
final class ChatServiceImpl extends ServiceImpl implements ChatService {
  final ObservableInt _unread = ObservableInt(value: 0);
  final StreamController<int> _counts = StreamController<int>.broadcast();
  StreamSubscription<DeviceNetwork>? _networkSub;

  @override
  Observable<int> get unread => _unread.observable();

  @override
  void open(String room) => listenToCounts();

  @override
  Future<void> initialize() async => listenToNetwork();
}

extension on ChatServiceImpl {
  void listenToNetwork() => _networkSub = daemon.network.stream.listen(onNetwork);

  void onNetwork(DeviceNetwork network) => _unread.value = network.isOnline ? _unread.value : 0;

  void listenToCounts() => _counts.stream.listen(onCount);

  void onCount(int count) => _unread.value = count;
}
