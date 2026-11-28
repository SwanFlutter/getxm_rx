## 1.0.0

- `Workers` is back: a small group of `Worker`s that can be released with a
  single `dispose()` call. It existed in the `get_rx` layer of `get_x_master`
  and was missing from the extracted core, which blocked `get_x_master` from
  delegating its reactive layer to this package.
- `Worker.disposed` is now the public flag the group checks, so a worker is
  never disposed twice.



First publish of `getxm_rx` (the publishable name for the codebase developed
locally as `get_rx`). The `get_core` part of `get_x_master` is merged into the
package, so `getxm_rx` is now the complete state-management core: one import,
no `get_core` package.

**Structure**

- `lib/src/get_core`: `Get`, `GetInterface`, `SmartManagement`,
  `LogWriterCallback`/`defaultLogWriterCallback`, `ValueUpdater` and
  `ambiguate`, exported from `package:getxm_rx/getxm_rx.dart`.
- The package is pure Dart (only `package:meta`):
  - `Engine` (`WidgetsFlutterBinding.ensureInitialized`) is not ported; call
    it in your Flutter app instead.
  - The Flutter routing fields `routerDelegate`/`routeInformationParser` are
    dropped — routing belongs to the Flutter layer, not to this core.
  - `isLogEnable` defaults to `!bool.fromEnvironment('dart.vm.product')`,
    matching `kDebugMode` without importing Flutter.

**Fixes**

- `RxSet.add` no longer notifies when the element was already present.
- `RxMap[wrongKey]` returns `null` instead of throwing on a key of the wrong
  type, like a standard `Map`.
- `close()` on an Rx nobody ever listened to no longer allocates a throwaway
  `GetStream`; a stream created after `close` comes back already closed.
- `RxBool`/`RxnBool` `toggle()` goes through the `value` setter, keeping the
  change-detection bookkeeping consistent.

**Publishing**

- `repository`/`issue_tracker` fields and CI (format, analyze, test) added.
- Runnable Flutter demo under `example/`.



First release of the standalone reactive layer, built from the `get_rx` part
of `get_x_master`.

**Structure**

- `lib/src` holds `rx_stream`, `rx_types` and `rx_workers`.
- The library does not depend on Flutter; only `package:meta` is used.
- `Get.log` in the workers is replaced by `RxLogger.logger` (silent by default).

**Performance**

- `GetStream` notifies synchronously and queues listener additions/removals
  instead of scheduling `Future.delayed(Duration.zero)`.
- `GetStream.length` is non-nullable, `hasListeners` is safe after `close`, and
  `close` is idempotent.
- `NotifyManager` allocates its stream and subscription map lazily.
- Reactive collections notify once per mutation; `RxList operator +` does not
  notify twice anymore and `RxMap.remove` does not notify for a missing key.
- `MiniStream`/`FastList` are array-backed.
- `interval` and `debounce` cancel their pending timers when disposed.

**API changes**

- `LightSubscription` receives its `GetStream` in the constructor;
  `GetStreamTransformation` receives the source `GetStream`. The unused
  `AddSubscription`/`RemoveSubscription` typedefs were removed.
- `MiniStream.close` throws a `StateError` instead of a String.
- `NotifyManager` exposes `isClosed`.
