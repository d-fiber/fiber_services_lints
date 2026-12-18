# Turning the rules on

The `analysis_options.yaml` of a services package that depends on `fiber_services`:

```yaml
include: package:fiber_services/lints.yaml
```

A service whose contract hands out its mutable observable:

```dart
abstract interface class SyncService {
  Observable<bool> get isSyncing;
}

@Service()
final class SyncServiceImpl extends ServiceImpl implements SyncService {
  final ObservableBoolean _isSyncing = ObservableBoolean();

  @override
  Observable<bool> get isSyncing => _isSyncing;
}
```

`dart analyze` reports `read_only_observable_from_service` on `_isSyncing`, and `service_closes_resources` on the field, which `dispose()` never closes. `dart run fiber_services:fix` writes both fixes:

```dart
  @override
  Observable<bool> get isSyncing => _isSyncing.toObservable();

  @override
  Future<void> dispose() => closeIsSyncing();
}

extension on SyncServiceImpl {
  Future<void> closeIsSyncing() => _isSyncing.close();
}
```

# Overrides that only orchestrate

An implementation whose `init()` does the work itself:

```dart
@override
Future<void> init() async {
  _database = await ServicesTables.open();
  daemon.network.stream.listen((network) {
    log.sync.networkChanged();
  });
}
```

`dart analyze` reports `service_overrides_call_extension` on each statement, and `service_stream_subscription_field` on the `listen` whose subscription is kept nowhere. Once fixed, each step is a method of the extension, the subscription is kept in a field at the bottom of the class, and `dispose()` cancels it:

```dart
@override
Future<void> init() async {
  await openDatabase();
  listenToNetwork();
}

@override
Future<void> dispose() => cancelSubscriptions();

StreamSubscription<NetworkState>? _networkSub;
}

extension on SyncServiceImpl {
  Future<void> openDatabase() async => _database = await ServicesTables.open();

  void listenToNetwork() => _networkSub = daemon.network.stream.listen((network) => log.sync.networkChanged());

  Future<void> cancelSubscriptions() async => _networkSub?.cancel();
}
```
