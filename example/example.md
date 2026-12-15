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
  Future<void> dispose() async {
    await _isSyncing.close();
  }
```
