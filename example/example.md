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

`dart analyze` reports `read_only_observable_from_service` on `_isSyncing`. `dart run fiber_services:fix` writes its fix, a view the app can only read:

```dart
  @override
  Observable<bool> get isSyncing => _isSyncing.observable();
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

`dart analyze` reports `service_overrides_call_extension` on each statement, and `service_stream_subscription_field` on the `listen` whose subscription is kept nowhere. Once fixed, each step is a method of the extension, and the subscription is kept in a field at the bottom of the class, where a `listenTo` that runs again finds it to cancel:

```dart
@override
Future<void> init() async {
  await openDatabase();
  listenToNetwork();
}

StreamSubscription<NetworkState>? _networkSub;
}

extension on SyncServiceImpl {
  Future<void> openDatabase() async => _database = await ServicesTables.open();

  void listenToNetwork() => _networkSub = daemon.network.stream.listen((network) => log.sync.networkChanged());
}
```
