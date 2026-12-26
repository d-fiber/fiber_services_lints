## 6.0.2

* Requires `fiber_lint` 1.6.9 or later, its latest version.
* The fix convergence corpus runs on fiber_services 11.0.1.

## 6.0.1

6.0.0 targeted fiber_services 11 but its fixes still wrote 10's forms; they now write 11's.

* The quick fix of `job_annotation` and its message write `@Job(name: 'x')`, the shape fiber_services 11 takes.
* `job_name_format` reads the name of `@Job(name: 'x')`, so it reports a bad job name on fiber_services 11 again.
* The fix of `service_no_jobs_facade` writes `add(task: ...)`, and it moves the `key`, `latest` and `state` reads of `Jobs` to `jobs`, after the renames of fiber_services 11.
* The fix convergence corpus runs on fiber_services 11.
* Requires `fiber_lint` 1.6.8 or later.

## 6.0.0

The rules follow the setup hook of fiber_services 11.0.0, `Future<void> initialize()`, which every service overrides in place of `init()`, and the database tables of fiber_database 3, built with `ServicesTables()` and set up with `initialize()`. A code written in `analysis_options.yaml` under its former name is no longer read: write the new one.

### Breaking changes

| Removed or renamed | Replacement |
|---|---|
| rule `service_single_database_open` | `service_single_database` |
| rule `service_init_only` | `service_initialize_only` |
| rule `service_no_empty_init` | `service_no_empty_initialize` |
| rule `late_field_set_in_init` | `late_field_set_in_initialize` |
| rule `event_listen_in_init` | `event_listen_in_initialize` |
| rule `permission_request_in_init` | `permission_request_in_initialize` |
| the hook `init()` read by every rule and quick fix | `initialize()` |
| `service_hook_signature` form `void init() => ...` | `Future<void> initialize() async => ...` |
| `service_hook_signature` forms `Future<void> init() => ...` and `Future<void> init() async { ... }` | `Future<void> initialize() => ...` and `Future<void> initialize() async { ... }` |
| `service_single_database` on `ServicesTables.open()` | `service_single_database` on `ServicesTables()` |
| `observable_in_contract` on a `watchX()` method next to a value `x` | nothing: a stream next to a value is a getter, `xStream`, `xChanges` or `onXChanged` |
| `permission_request_in_initialize` on `permissions.requestAll(parts)` | `permissions.request(parts)` |
| quick fix id `fiber.fix.removeEmptyInit` | `fiber.fix.removeEmptyInitialize` |

* `service_hook_signature` reads `Future<void> initialize()` of `ServiceImpl`: every form returns `Future<void>`. An arrow that returns a `Future` drops `async`, `Future<void> initialize() => loadVersion();`; an arrow or a block that awaits nothing takes `async`, `Future<void> initialize() async => listenToNetwork();`; a block that awaits several steps is `Future<void> initialize() async { ... }`. The quick fix writes these forms.
* `service_initialize_only` writes the `@Initialize()` function as `void` when `initialize()` awaits nothing and returns no `Future`, and as `Future<void>` otherwise.
* `service_impl_member_order`, `service_async_needs_await`, `service_stream_resubscribe`, `service_stream_subscription_field`, `service_constructor`, `service_overrides_call_extension` and the stream analysis name and read `initialize()`.
* The quick fixes that move work out of an override name a setup of the tables `initializeDatabase`, as `await _database.initialize()` reads.
* The convergence corpus case `init_only` is `initialize_only`, its service `OfflineFollowService`.

### Dependencies

* Raises `fiber_lint` to `^1.6.4`. The package turns on the rules of the naming guide in its own `analysis_options.yaml`, `no_watch_word`, `no_scoped_verb`, `root_selectors`, `initialized_flag` and `no_open_word`, with the other rules of fiber_lint, and follows them.

## 5.2.1

### Dependencies

* Raises `fiber_lint` to `^1.5.0`: the rules leave alone every file that a generator writes, not only the `.g.dart` parts, and the fix command reports a failure of `dart format`.

## 5.2.0

* The rules and quick fixes are built on the base types of fiber_lint: every rule is a `CodeRule` with a `RuleVisitor`, and every quick fix an `AutomaticFix`, a `SingleLocationFix` or an `AcrossFilesFix` that lists its `TextEdit`s. The names, messages, offsets and edits stay the same.
* `TextName`, `RawLogCall` and `WriteNameInSnakeCase` come from fiber_lint, and the fixes that edit other files of the package read them through its `PackageFiles`.
* The analysis is split by family: services, types, jobs, events, members, streams, hooks, helpers, groups, database, text and syntax, one class per file, without folder cycles. The `@Log` and `@Analytics` groups share one sealed `ServiceGroup`, with one rule and one quick fix base for their name and tag format; the names of tables, views and columns are one sealed `DatabaseName`.

### Dependencies

* Raises `fiber_lint` to `^1.4.0`.

## 5.1.2

* Requires `fiber_lint` 1.3.0 or later, its latest version, and checks the fixes of the convergence corpus against `fiber_services` 9.0.2.

## 5.1.1

* Every Dart file, the files of the convergence corpus included, starts with the full Fiber copyright header followed by a blank line.

## 5.1.0

* Adds the rules of the permissions of fiber_services 8.0.0, both warnings:
  * `service_no_permissions_facade`: no `Permissions.instance` in `lib/src/`. The build writes the native files from the `permissions` getter of the services only, so a permission read elsewhere is missing from `Info.plist` and `AndroidManifest.xml`.
  * `permission_request_in_init`: a service never asks for a permission from its `init()`, directly or through a method of its extension, so that no dialog of the system shows as the app starts.
* `permissions` joins the tools of `ServiceImpl` that an override reaches through a method of its extension.
* Depends on fiber_lint 1.2.10.

## 5.0.1

* `model_in_models_folder` leaves the `@Analytics` group of a file of services in its file, as it does its `@Log` group: the group was reported as a model to move to `lib/models/`.

## 5.0.0

* Breaking: removes `analytics_event_name` and its quick fix, with `AnalytikaEvent`, which fiber_services_analytika 2.0.0 removes. A service declares its events in an `@Analytics` group instead, each one a `@Track()` method named after the tag and the method.
* Adds the rules of the `@Analytics` groups, each one the match of a rule of the `@Log` groups, all warnings:
  * `analytics_group_name`: for the contract `<X>Service`, the group is `<X>Analytics` with the tag `<x>` in snake case. Its quick fix renames the group and its tag.
  * `analytics_in_service`: a group lives in the file of a service, one per file.
  * `analytics_name_format`: the tag and the name of an `@Analytics` are in snake_case. Its quick fix writes them so.
  * `typed_analytics_only`: no `Analytika` facade in `lib/src/`: a service sends and reads its events through `analytika`. Its quick fix writes `Analytika.interactions.errorShown`, `retried` and `searched` on `analytika`.
* Adds `analytics_field_type`, a warning on a parameter of a `@Track` that is not a number, a bool, an enum, an extension type over a number or a bool, or a `@Json` model of them, each nullable or not: a `Duration` becomes an `int` whose name carries the unit.
* Adds `analytics_no_personal_data`, a warning on a parameter of a `@Track` that holds a `String`, or whose name, or the name of a field of its model, holds a word of personal data such as `email`, `name`, `address`, `user`, `device` or `id`, matched as a whole word.
* `service_file_order` puts the `@Analytics` group right below the `@Log` group, above the jobs.

## 4.4.0

* Adds `retention_at_most_thirty_days`, a warning: the logs, the analytics, the measures of Chrono and the crashes of Blackbox are kept on the device 30 days at most. It reports a constant longer than 30 days given to `keepFor` of `LogOptions`, `Logan.initialize`, `ChronoOptions` and `BlackboxOptions`, and to `retentionDays` of `AnalytikaOptions` and `Analytika.initialize`, which the packages cut down to 30 days when the app runs. Its quick fix removes the argument, so the default of 30 days applies. A value known only when the app runs is left to that cut.

## 4.3.1

* Requires `fiber_lint` 1.2.9 or later, its latest version.

## 4.3.0

* `service_helper_name` reads `_x.set(x)` on an observable as it reads `_x.value = x`: a helper with this one instruction is named `setX`, such as `setIsBusy` for `_isBusy.set(isBusy)`. `set(true)` and `set(false)` of fiber_observable 3.0.0, which replace `setTrue()` and `setFalse()`, still leave the helper free to take its own name, such as `markBusy`.

## 4.2.0

Rules on the use of the `@Event` of fiber_services 5.2.0. A package without events sees no change.

* Adds `event_service_scope`, a warning: only the service of the file of an event sends it. A send of an event of another file, which does not compile since `send` is written for the file of the event alone, says which service to ask; a call of `sendInternal`, which only the generated code makes, is reported too.
* Adds `typed_events_only`, a warning: a file of services reaches the events through `events` alone, never through `EventHub`, which holds the listens, nor `FakeEvents`, which the build writes for the tests.
* Adds `event_listen_in_init`, a warning: a service listens to an event once, from its `init()`, through the `listenTo` method `init()` calls. A listen that can run again, one in a lazy service, which has no `init()`, and one outside a service are reported.
* `background_job_access` also reports `events` and `EventHub` in a task with `isBackground: true`, which the build refuses.
* `event_name_format` reads the names as `service_name_format` does, and its message suggests the name its fix writes.

## 4.1.0

Every name written as text in an annotation is in snake_case, and the build writes the Dart members it gives in lowerCamelCase.

* Adds `service_name_format`, a warning with a fix: the `name` of a `@Service` is in snake_case, such as `@Service(name: 'shared_prefs')`, which still gives `Services.settings.sharedPrefs`. The fix writes the name in snake_case; no call changes. Goes with fiber_services 5.1.0, whose build refuses any other form.
* Adds `log_name_format`, a warning with a fix: the `tag` and the `name` of a `@Log` are in snake_case, as fiber_log 3.0.0 requires. The fix writes them in snake_case; the getter on `log` stays the same. The entries written before keep their old tag.
* Adds `table_name_format`, a warning with a fix: the `name` of a `@Table` or of a `@DatabaseView`, and the name of a `@ColumnName`, are in snake_case. The fix writes the name in snake_case, and keeps the old name of a table or a column the devices may hold in `renamedFrom:` or `@RenamedFrom`, so the next version renames them and keeps their rows.
* `job_name_format` gets a fix that writes the name in snake_case. The build never accepted another form, so no job is saved under the old name.
* Adds the rules of the declaration of an `@Event` of an upcoming fiber_services: `event_annotation`, `event_field_type`, `event_in_service`, `event_name_format` and `event_name_matches_class`, and the rules on the shape and the layout of a file of services read its events. A package without events sees no change.

## 4.0.1

* Adds `service_helper_inline`, a warning with a fix: a helper of the extension of a service whose body is one call of a field, or of `log`, `analytika`, `jobs`, `events` or `daemon`, given only its parameters, getters of them, literals or enum values, and that the file calls once as a statement, is written where it is called. `void removeAt(int index) => _drafts.removeAt(index);` and `void logDiscarded(DraftId id) => log.draft.discarded(id: id);` go; a helper whose call holds a closure, a condition, an operator or an object built in place, one of several statements and one called twice stay. The fix writes the call in place, its parameters replaced by their arguments, and deletes the helper.
* `service_overrides_call_extension` accepts such a call written in an override, so it never asks for the helper `service_helper_inline` removes. A call that reads a field in its arguments, `log.task.loaded(count: _tasks.value.length)`, is still work for the extension.
* `service_helper_name` no longer names a helper that `service_helper_inline` reports.

## 4.0.0

* **Breaking:** follows fiber_services 4.0.0, where `@Job` takes `isBackground` instead of `Job.background`, a periodic job overrides `JobTask.every` instead of `@Job(every:)`, and a service adds its jobs through `jobs`. `job_in_service_file` accepts a periodic job, which no service adds, in the file of the service it reads with `context.service`; a job that is neither added nor periodic is still reported. Run `dart run fiber_services:fix` on a package of fiber_services 3 first: it moves the jobs to the new shape.
* Adds ten rules on the jobs, each a warning:
  * `service_no_jobs_facade`: a service reads and changes the jobs through `jobs`, never through the static `Jobs`, which the screens read. Its fix writes `jobs.cancel(id)`, `jobs.pending` and the other reads, and `jobs.<folders>.<job>.add(X(...), after: ..., runAt: ...)` for a job of the file built in place.
  * `job_service_scope`: a job reads only the service of its file with `context.service`, and a service builds only the jobs of its own file.
  * `background_job_access`: a task of `@Job('…', isBackground: true)` reaches neither `context.service`, `log`, `analytika`, `daemon`, nor `Services`, `Logan`, `Analytika`, `Jobs` or a widget: it returns what is worth logging in its result.
  * `periodic_job_constructor`: a periodic job has a const unnamed constructor without parameters, which the queue builds it with. Its fix makes a constructor without parameters const.
  * `periodic_job_unique`: a periodic job does not override `unique`, which counts for nothing. Its fix deletes the getter.
  * `job_every_constant`: `every` returns a constant, positive `Duration`, or `null`.
  * `job_field_type`: each field of a job is `final`, and an `int`, `double`, `bool`, `String`, `DateTime`, `Duration`, `Uint8List`, an enum, an extension type over one of them, nullable or not, or a type of `@Convert`: the types the build stores.
  * `job_name_format`: the name of a `@Job` is in snake_case, starts with a letter, and is not taken by another job of the file; the build refuses two jobs of one name across files.
  * `job_retry_without_attempts`: a job whose `retry` is `RetryPolicy.none()` does not answer `JobOutcome.retry()`.
  * `job_param_needs_default`: a parameter that the part of a job does not read yet, so that the jobs already saved do not have it, is nullable or has a default value.
* The method the extraction fixes write for `jobs.<folders>.<job>.add(...)` is named `enqueue` and the job, as it was for `Jobs.enqueue`.
* The convergence corpus runs on fiber_services 4.0.0, and its jobs cases go through `jobs`.

## 3.1.4

* `service_json_by_hand` reads a `List` or a `Map` as JSON only when its elements, or its keys and values, are JSON too: a helper that builds a `List<SettingsNotice>` from a model is left alone.

## 3.1.3

* Requires `fiber_lint` 1.2.8 or later, its latest version, whose fixer no longer writes two members of the same name in one pass.

## 3.1.2

* `contract_observable_state` leaves alone the getters that never change: one that every implementation keeps in a `final` or `late final` field whose type is not a collection and has only `final` fields, down to the types of the package (an `Observable`, a function or a type of another package counts as fixed), such as `late final CapabilityAccess access = CapabilityAccess(...)`, and every getter of an internal contract, `@Service(isInternal: true)`, which only other services read.

## 3.1.1

* The fix of `service_dependency_name` renames the label of a named `this._x` in every call of the constructor in the package, such as `SyncServiceImpl(tasks: tasks)` in a test bed, so the package still compiles.
* The fix of `service_overrides_call_extension` returns the future of the new method from an arrow body or a `return`, with no `await`: `Future<void> refresh() async => keepEntries();`.

## 3.1.0

* The rules read the services of `fiber_web_services`, the services side of the web projects, as those of `fiber_services`: its `@Service`, `ServiceImpl`, `@Job` and `@Initialize`. A web project turns them on with the plugin of `fiber_web_services/lints.yaml`, which no longer keeps its own copy of the rules.

## 3.0.0

* **Breaking:** follows fiber_services 3.0.0, where a `PreferenceObject` or a `PreferenceObjectOrNull` of a model takes no `toJson` and no `fromJson`: the build reads them from the model.
* Adds `service_json_by_hand`, a warning without a fix: a function or a method of a file of `lib/src/` that writes a model of the package as JSON (it takes the model and returns a map or a list it builds) or reads it from JSON (it takes an `Object?` or a `Map` and returns the model, reading keys or testing against `Map`). The model carries its JSON with `@Json()`. The message names the private constants of the keys that only these functions read, which go with them. A call to `Cost.fromJson(json)` or `cost.toJson()` is left alone. There is no fix: the keys the build writes may differ from those already stored.
* The convergence corpus runs on fiber_services 3.0.0 and has a `json_model` case.

## 2.1.0

* Adds three order rules, each a warning with a fix:
  * `contract_member_order`: a contract declares its observables, its other getters, its methods that return a value, then its methods that change something (those that return `void` or `Future<void>`), each group in the order it is written. Its fix writes the members again in that order; `service_impl_member_order` then orders the implementation alike.
  * `service_dependency_order`: the fields the constructor sets, and the parameters that set them, are sorted by the name of their type, `_clock` (`ClockService`) above `_task` (`TaskService`). Its fix sorts the fields and the parameters of each constructor.
  * `service_extension_member_order`: the helpers of the extension come in the order the class first calls them, its members read from the top, depth first, so a helper is followed by the helpers it calls and an `on<X>` comes right below its `listenTo<X>`; the helpers the class never calls come last. Its fix writes the helpers again in that order.
* Adds `service_hook_signature`, a warning with a fix: `init()` is `void init() => ...` when nothing is awaited, `Future<void> init() => ...` for one step that is, and `Future<void> init() async { ... }` for several. `FutureOr<void>`, an `async` arrow, a block of one `await`, or a `void init()` whose arrow returns a `Future` are reported. Its fix writes the form, removing `async` and the `await` of a single step.
* Adds `service_no_services_facade`, a warning without a fix: a file of `lib/src/` that declares a service or a job never reads `Services` or `FiberServices`, and a service receives the services it needs in its constructor. The `run` of a job is left alone, since the queue creates a job with no service to give it.
* The convergence corpus has an `order` case and runs on fiber_services 2.1.1.

## 2.0.0

* **Breaking:** follows fiber_services 2.0.0, where a service has no `dispose()` and lives as long as the app:
  * Removes `service_closes_resources` and its fix: what a service opens stays open, and nothing releases it.
  * `service_impl_member_order` orders the hooks of `ServiceImpl` without `dispose`: `init`, `log`, `analytika`, `daemon`, then the timers and the subscriptions.
  * The fix of `service_overrides_call_extension` no longer gathers the cancels of `dispose()` into `cancelSubscriptions()`.
* **Breaking:** follows fiber_log 2.0.0 and fiber_observable 2.0.0: a group of log messages is a class annotated with `@Log` (the `@LogMessages` of fiber_log 1 is still read), the free text of `Logan.info(...)` is reported by `typed_log_messages_only` like the one of `Log.info(...)` before, and `read_only_observable_from_service`, `read_only_observable_in_contract`, `observable_in_contract` and `contract_observable_state` ask for `observable()`, which the fixes now write, instead of `toObservable()`. The fix of `typed_log_messages_only` writes `@Log(tag: ...)`.
* **Breaking:** `service_stream_subscription_field` keeps a subscription in a field only when it can run again. A service lives as long as the app, so a subscription that runs once, from `init()` or a `listenTo` that only `init()` calls, is never cancelled: it is kept in no field, `void listenToNetwork() => daemon.network.stream.listen(onNetwork);`. One that can run again, from a handler, an override the app calls or a `listenTo` called from there, is kept in `StreamSubscription<T>? _<what>Sub;` at the bottom of the class, and `service_stream_resubscribe` cancels it first. Two new fixes remove the field and the assignment of a subscription that runs once, or declare the field of one that can run again and write the subscription to it, adding or removing the import of `dart:async` as needed.
* `service_file_order` places the jobs of a service file, the classes annotated with `@Job`, after its log messages and before its contract, in the order they were written; its fix moves a job with its doc comment and annotations.
* Adds `service_init_only`, a warning without a fix: a service whose contract has no member and whose implementation holds nothing and only overrides `init()` is an `@Initialize()` function of `lib/init.dart`. A service that receives another service, keeps a field, overrides another member, declares a job in its file, or whose work reads `log`, `analytika` or `daemon`, is left alone.
* The convergence corpus runs on fiber_services 2.0.0.

## 1.5.0

* Adds three rules, each a warning with a fix:
  * `service_dependency_name`: a field that keeps a service the constructor receives is named after the getter of that service, `_` followed by its contract without `Service` in lowerCamelCase (`final TaskService _task;`), or the `name` of its `@Service(name: ...)`. Its fix renames the field and its uses in the file.
  * `service_helper_name`: a helper of the extension whose body is one named step takes the name of that step: `close<X>` for `_x.close()`, `cancel<X>` for `_xTimer?.cancel();` with or without `_xTimer = null;`, `log<Message>` for `log.<group>.<message>(...)`, `save<X>` for `_x.set(...)` or `_x.update(...)` on a preference, and `set<X>` for `_x.value = x` or `_x = x` from its parameter. A name another member already has is left alone. Its fix renames the helper and its calls.
  * `service_timer_field`: a field that keeps a `Timer` is private, named `_<what>Timer`, nullable, neither `late` nor `final`; `_timer` takes the name of the service, `_syncTimer`. Its fix renames the field and its uses, makes it nullable and drops `late` and `final`.
* `service_impl_member_order` places the timers below the hooks, above the subscriptions.
* The fixes no longer write a name that ends with a number: a name already taken gives `run<Name>`, and a fix that finds neither free writes nothing.
* The fix of `service_overrides_call_extension` saves a preference with `save<X>`, and reuses a helper that does the same thing whatever its name; the fix of `service_closes_resources` reuses a helper that already releases the field.
* Turns on `avoid_types_on_closure_parameters` in the package itself, and depends on fiber_lint 1.2.6.

## 1.4.0

* `service_stream_resubscribe` also checks the `listenTo` methods that keep their subscription in a field. One that can run again, called from a handler or from any other method than `init()`, cancels the previous subscription itself, with `_xSub?.cancel();` and `_xSub = null;` then a blank line above `_xSub = ....listen(...)`; its caller never does. One called once from `init()` stays an arrow without them. Its new fix moves the two statements from the caller into the `listenTo`, writes them there, or removes them from a `listenTo` that runs once.
* The fix of `service_stream_listener_handler` that writes a handler in the `listen` no longer writes the type of its parameter.
* Depends on fiber_lint 1.2.5, whose `prefer_arrow_body` leaves that three-statement `listenTo` as a block.

## 1.3.0

* Adds five rules, each a warning:
  * `service_class_shape`: the contract of a service is an `abstract interface class` whose members have no body, and its implementation a `final class`. Its fix writes the modifiers.
  * `service_constructor`: a service that receives no other service declares no constructor. Its fix deletes a constructor that does nothing.
  * `preference_key`: the key of a preference is a string literal, in snake_case with an optional `init.` prefix, that no other preference of the package has. Its fix writes the key in snake_case, unless another preference has it.
  * `job_annotation`: a class that extends `JobTask` is annotated with `@Job`, or `Jobs.enqueue` throws. Its fix writes `@Job('<the class in snake_case>')`.
  * `job_in_service_file`: a job is declared in the file of the service that enqueues it, below its extension.
* Runs every fix on a corpus of services until a pass finds nothing to fix, and checks that the code compiles, that no rule reports anything, and that the files are exactly the expected ones: `dart test -P convergence`, with the Flutter SDK.

## 1.2.0

* Adds twelve rules, each a warning:
  * `service_no_swallowed_catch`: a `catch` that neither rethrows, throws nor logs hides a failure.
  * `service_async_needs_await`: a method that is `async` but awaits nothing; when nothing is awaited, it and its contract become synchronous. Its fix removes `async` when the body returns the Future itself. `init()`, `dispose()` and `start()` are left alone.
  * `service_override_single_guard`: an override with more than one guard moves them into one `can…()` check of its extension.
  * `service_single_database_open`: the tables of a package are opened by one service only.
  * `service_no_empty_init`: an empty `init()` is removed, with its fix.
  * `service_no_static_state`: a service keeps its state in instance fields; only a private `const` stays static.
  * `contract_no_stream_controller`: a contract gives no `StreamController` nor any other `Sink`.
  * `contract_observable_state`: a getter of a contract gives an `Observable`, a `Stream` or a `Future`, never a value read once.
  * `service_getter_no_work`: a getter of a service reads a field or an observable, and does no loop nor collection work on each read.
  * `service_mutable_state_observable`: a field changed after creation, or a final list, set or map changed in place, is an observable.
  * `service_no_shadowing`: a local, a parameter or a closure parameter does not take the name of a member of the service.
  * `service_doc_sentence`: the doc of a member of a contract ends its last sentence, with its fix that adds the period.
* Moves with the fix of `service_overrides_call_extension` the cancels of subscriptions written in `dispose()`, as `await _networkSub?.cancel();`, into `cancelSubscriptions()`, the method `service_closes_resources` writes, rather than into a method each.

## 1.1.3

* Writes code that compiles with the fix of `service_closes_resources` when it turns a `dispose() async => …` into a block: a call that returns `void` is no longer awaited, and an `await` already written is not doubled.
* Writes a nullable future, such as `_networkSub?.cancel()`, moved by the fix of `service_overrides_call_extension` as `Future<void> cancelNetworkSub() => _networkSub?.cancel() ?? Future<void>.value();`, rather than a method that returns `Future<void>?` or is `async` and awaits nothing.
* Names the methods that fix writes after what they do: `incrementAdded` for `_added++`, `increaseTotal` for `_total += count`, `enqueueUploadTask` for `Jobs.enqueue(task: UploadTask(title))`, `toUtcNow` for `DateTime.now().toUtc()`, `readCounts` for `_counts.stream`, and `runSync` rather than `syncSync` when the method repeats the name of what it is called on.
* Reports a service that implements several interfaces, as `implements FlagService, Resettable`, with `service_impl_contract` alone, which names them: `service_name_suffix` no longer asks to rename it `FlagServiceImplService`, nor `service_file_name` to move it.

## 1.1.2

* Names the methods the fix of `service_overrides_call_extension` writes after what they do: `setTotal` for a field written, `readEventsLength` for a vague getter read with its owner, `archiveNameOf` for a private function without its `_`, and `delayedFuture` for a named constructor.
* Writes with the same fix a field set to a value that reads nothing of the service, or a preference given such a value, as the call of a setter with a parameter, `setVolume(0)` with `void setVolume(double volume)`, and reuses it for every other value. A preference set to `null` gets `clearToken()`. A call of a method of the extension only has its value moved, rather than being wrapped in a second method.
* Leaves a top-level `const` alone with `service_overrides_call_extension`, and calls a getter a getter in its message.
* Writes `Future<void> name() async => …` for a nullable future and for a `Future<dynamic>`.
* Calls the statements that come before the subscription, with the fix of `service_stream_listener_alone`, before the `listenTo` call, so they keep their order.
* Moves with the fix of `service_stream_listener_handler` a subscription made inside a handler to its own `listenTo` method.
* Counts with `service_stream_listener_handler` the cancel and the reset of a subscription with it wherever they sit above it, and leaves out a `return;` without a value.
* Names the typed log message the fix of `typed_log_messages_only` writes after the first words of the text, at most three, before its first value or punctuation, as `paymentCancelled`. Its parameters are `lineCount` for `lines.length` and `winnerId` for `winner.id`; an enum read as `.name` is given as the enum, and a name already taken is numbered. The `tag:` constant that nothing else reads is removed.
* Takes `fiber_lint` 1.2.3, whose fix command applies every method added at the end of the same extension in one run.

## 1.1.1

* `time_from_clock_service` leaves `lib/init.dart` alone: its `@Initialize()` functions run before any service, the `ClockService` included, exists.

## 1.1.0

* Adds `service_overrides_call_extension`: an override of a service, `init` and `dispose` included, only calls the methods of its extension, with its parameters, local variables, `if`, `return`, `throw` and literals. A field of the class, `log`, `analytika`, `daemon`, a preference or a top-level variable of the file, `.stream`, `.listen`, `.value =`, a static member and a constructor are reported, except a constructor thrown as an `Error` or an `Exception`, a `const` constructor, an enum value and a `static const`. Its quick fix moves the statement into a new method of the extension, named after what it does, such as `openDatabase` or `logLoaded`.
* Adds `service_stream_listener_name`: a method of the extension that subscribes to a stream is named `listenTo` and what the stream gives, such as `listenToNetwork`, with a quick fix that renames it.
* Adds `service_stream_listener_alone`: a `listenTo` method holds its one subscription and nothing else, with a quick fix that moves the other statements to a method called right after it.
* Adds `service_stream_listener_handler`: a simple handler, at most three statements and no loop, `try`, `switch` nor function of its own, is a function written in the `listen`; a complex one is a method of the extension given by name. Its quick fixes write the method in the `listen`, or move the function to a method `on` and what the stream gives.
* Adds `service_stream_resubscribe`: a subscription nested in the handler of another one cancels the previous one first, with `_userSub?.cancel();` then `_userSub = null;`, and a quick fix that writes them.
* Adds `service_stream_subscription_field`: a service keeps each subscription in a private, nullable field named `_<what>Sub`, neither `late` nor `final`, declared at the bottom of the class, with a quick fix that renames, makes nullable and moves the field.
* Adds `typed_log_messages_only`: a file of `lib/src/` writes only the typed messages of its `@LogMessages` group, never a free text with `log.info` and the other severities, nor with `Log`. Its quick fix declares the message in the group, creating the group and its `part` when there is none, turns each value of the text into a named parameter, and calls it; `dart run fiber_services:build` then writes it.
* Adds `service_private_constants`: a top-level variable of `lib/src/`, a constant or a preference, is private, and no other file reads it, with a quick fix that makes it private.
* Adds `service_enum_in_its_file`: an enum of a service is public and read by the file of that service only; an enum two files read goes to `lib/models/`. A quick fix makes a private enum public.
* Adds `only_service_files_in_src`: a file of `lib/src/` declares a service; a `part` written by hand, or a file of functions and constants, is reported.
* Adds `contract_without_extension`: an extension on the contract of a service is reported, since everything the app reads is in the contract, documented.
* Adds `one_service_per_file`: a file holds one contract and one service.
* Adds `service_reserved_names`: a service and its contract never name a member `create`, which the builder refuses, nor `override`, which hides `@override`.
* Adds `service_start_order`: a service never needs a service of a larger `order`, which the builder refuses; a lazy dependency is followed to what it needs.
* Adds `initialize_functions`: an `@Initialize()` function is a public function of `lib/init.dart` without parameter that returns `void` or `Future<void>`, and that file holds nothing else but its imports and the private `final` preferences they read, as the builder asks, with a quick fix that writes a private function one of them calls in its place; `preference_in_service_file` accepts those preferences.
* `service_file_order` puts the implementation right below its contract, with nothing in between, and its unnamed extension at the bottom of the file.
* `model_in_models_folder` keeps the enums of a file of services, and leaves the functions and variables of a file without service to `only_service_files_in_src`.
* `service_helpers_in_extension` and `service_impl_member_order` read the public members of a service without contract as what the app reads, so the quick fix no longer moves them to the extension.
* `private_service_dependencies` names a public field that keeps a state as such, and leaves the subscriptions to `service_stream_subscription_field`.
* `barrel_exports_contracts` asks for `show` and the service itself for a service without contract.
* `service_impl_member_order` leaves the subscriptions of a service to `service_stream_subscription_field`, which keeps them at the bottom of the class, below `dispose`, and its quick fix keeps them there.
* Depends on `fiber_lint` 1.2.2.
* `late_field_set_in_init` and `service_closes_resources` follow the methods of the extension that `init` and `dispose` call at any depth.
* The quick fix of `service_closes_resources` releases the field in a method of the extension, such as `closeIsSyncing()`, or `cancelSubscriptions()` for every subscription, and calls it from `dispose`.

## 1.0.1

* Requires `fiber_lint` 1.0.2, `analysis_server_plugin` 0.3.27, `analyzer` 14.8.0 and `analyzer_plugin` 0.14.21 or later, their latest versions.

## 1.0.0

* Provides the `fiber_services_lints` analyzer plugin, which `package:fiber_services/lints.yaml` turns on in a services package.
* Registers the rules of `fiber_lint` with their quick fixes, such as `prefer_arrow_body`, `named_parameters_from_two`, `use_log` and `no_fiber_ignore`, as warnings.
* Exports `servicesLints`, the rules of the services side, which `dart run fiber_services:fix` applies with the shared rules.
* Provides the rules of the services, which keep a service in one file named after its contract (`clock_service.dart` for `ClockService`): `service_in_contract_file`, `service_file_order` (constants, log messages, contract, then implementations), `service_name_suffix`, `service_file_name`, `service_impl_name` (`ClockServiceImpl`), `service_impl_contract`, `service_annotation`, `private_service_dependencies`, `log_messages_in_service` and `observable_in_contract`. `service_file_order`, `service_name_suffix`, `service_impl_name`, `service_annotation` and `observable_in_contract` have a quick fix.
* Provides the rules that keep the models of a services package in `lib/models/` and its services in `lib/src/`: `model_in_models_folder` and `service_in_src_folder`.
* Provides the rules of an implementation, which declares the fields its constructor sets, its constructors, its other fields, the members of its contract in the order of the contract, then `init` and `dispose`, and keeps its helpers in one unnamed extension right below it: `service_impl_member_order`, `service_helpers_in_extension` and `service_extension_layout`. `service_impl_member_order` and `service_helpers_in_extension` have a quick fix.
* Provides the rules that keep the contract of a service to what the app may hold: `service_contract_types` (only the models of `lib/models/`, other contracts, and the types of Dart and of other packages, never a row of a table, a generated type, a class of preferences, an implementation, a private type or a type of `lib/src/`), `read_only_observable_in_contract` (an `Observable<T>`, never an `ObservableBoolean` nor a preference), `read_only_observable_from_service` (the implementation returns `toObservable()`) and `documented_contract` (a doc comment on the contract and on each of its members). `read_only_observable_in_contract` and `read_only_observable_from_service` have a quick fix.
* Provides the rules of the preferences, which belong to the service that reads them: `preference_in_service_file`, a preference is a top-level `final` of the file of its service, and `preference_from_another_service`, no other file reads or writes it.
* Provides the rules of the library of the package, `lib/services.dart` for the package `services`: `barrel_exports_contracts`, which exports the contracts the app reads with `show` and the models, never an implementation, an internal service, a table, a preference or generated code other than `services.g.dart`; `contract_exported`, which exports the contract of every service that is not internal; and `empty_contract_internal`, which makes internal a service whose contract has no member. All three have a quick fix.
* Provides the rules of the life of a service: `service_closes_resources`, which asks `dispose()` to release every observable, database, stream controller or subscription and timer the implementation keeps in a field, `late_field_set_in_init`, which asks `init()` to set every `late` field, and `time_from_clock_service`, which keeps `DateTime.now()` inside the implementation of the `ClockService`. `service_closes_resources` has a quick fix.
* Provides the rules that name what a service writes after its owner: `log_group_name`, the group of log messages of `TaskService` is `TaskLogs` with the tag `task`, and `analytics_event_name`, an `AnalytikaEvent` is sent with the name of its class in snake case, `TaskAdded` as `task_added`. Both have a quick fix.
