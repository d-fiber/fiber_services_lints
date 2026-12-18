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
  Observable<String?> get token => _token.toObservable();

  @override
  Future<void> start({required String issued, required Duration lifetime}) async {
    cancelExpiryTimer();
    createExpiryTimer(lifetime);
    await saveToken(issued);
  }

  @override
  void dispose() => cancelExpiryTimer();

  Timer? _expiryTimer;
}

extension on SessionServiceImpl {
  void cancelExpiryTimer() {
    _expiryTimer?.cancel();
    _expiryTimer = null;
  }

  Future<bool> saveToken(String value) => _token.set(value);

  void expire() => unawaited(_token.set(null));

  void createExpiryTimer(Duration lifetime) => _expiryTimer = Timer(lifetime, expire);
}
