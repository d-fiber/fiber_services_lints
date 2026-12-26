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

An implementation whose `initialize()` does the work itself:

```dart
@override
Future<void> initialize() async {
  await _database.initialize();
  daemon.network.stream.listen((network) {
    log.sync.networkChanged();
  });
}
```

`dart analyze` reports `service_overrides_call_extension` on each statement. Once fixed, each step is a method of the extension. The subscription runs once, from `initialize()`, so it is kept in no field; a `listenTo` that can run again keeps it in a `_<what>Sub` field and cancels it first:

```dart
@override
Future<void> initialize() async {
  await initializeDatabase();
  listenToNetwork();
}
}

extension on SyncServiceImpl {
  Future<void> initializeDatabase() async => await _database.initialize();

  void listenToNetwork() => daemon.network.stream.listen((network) => log.sync.networkChanged());
}
```
