# getxm_rx

[![pub package](https://img.shields.io/pub/v/getxm_rx.svg)](https://pub.dev/packages/getxm_rx)
[![Pub Points](https://img.shields.io/pub/points/getxm_rx)](https://pub.dev/packages/getxm_rx/score)
[![Popularity](https://img.shields.io/pub/popularity/getxm_rx)](https://pub.dev/packages/getxm_rx/score)
[![Pub Likes](https://img.shields.io/pub/likes/getxm_rx)](https://pub.dev/packages/getxm_rx/score)
[![Platform](https://img.shields.io/badge/Platform-Android%20%7C%20iOS%20%7C%20Web%20%7C%20Linux%20%7C%20macOS%20%7C%20Windows-blue.svg)](https://github.com/SwanFlutter/getxm_rx)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
[![Dart](https://img.shields.io/badge/Dart-3.4%2B-0175C2.svg?logo=dart)](https://dart.dev)
[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B.svg?logo=flutter)](https://flutter.dev)
[![Dart CI](https://img.shields.io/github/actions/workflow/status/SwanFlutter/getxm_rx/dart.yml?branch=main&label=Dart%20CI)](https://github.com/SwanFlutter/getxm_rx/actions/workflows/dart.yml)
[![GitHub issues](https://img.shields.io/github/issues/SwanFlutter/getxm_rx)](https://github.com/SwanFlutter/getxm_rx/issues)
[![GitHub forks](https://img.shields.io/github/forks/SwanFlutter/getxm_rx)](https://github.com/SwanFlutter/getxm_rx/network/members)

State-management core for Dart and Flutter. This is the `get_core` + `get_rx`
pair of GetX (`get_x_master`), merged into one standalone, dependency-light
package.

> `getxm_rx` is the publishable name; it carries the same codebase that was
> developed locally as `get_rx` (taken on pub.dev).

## Why this package

- **One import, no Flutter, no `get_core` package.** The Get core and the
  reactive layer live together; the library depends only on `package:meta`,
  so it runs in Flutter apps, Dart servers, CLIs and tests.
- **Synchronous notifications.** Values are pushed to listeners through plain
  callbacks. No microtask, timer or object allocation per event.
- **Lazy resources.** Every `Rx` starts as a single value field. Its stream and
  its subscription map are created only when someone listens.
- **One notification per mutation.** Collection mutators update the inner
  collection and notify once instead of once per touched element.
- **Cancellable workers.** `interval` and `debounce` cancel their pending
  timers when the worker is disposed.

## Install

```yaml
dependencies:
  getxm_rx: ^1.0.0
```

```dart
import 'package:getxm_rx/getxm_rx.dart';
```

## Example

The [`example/`](https://github.com/SwanFlutter/getxm_rx/tree/main/example)
app shows the package driving a real Flutter UI: a tiny `RxScope` widget that
rebuilds on `Rx` notifications, an `RxInt` counter watched by `ever`/`once`
workers, an `RxList` todo list, a `debounce`-powered search and a reactive
theme switch.

```bash
cd example
flutter pub get
flutter run
```

## Get core

The merged `get_core` gives the package its GetX-compatible entry point:

```dart
Get.isLogEnable = true;                    // on by default outside release
Get.log = (text, {isError = false}) => myLogger(text);
Get.smartManagement = SmartManagement.full;

RxLogger.logger = (message) => Get.log(message); // bridge worker diagnostics
```

`ValueUpdater<T>` and `ambiguate` are exported as well. The Flutter-only
members of the original `get_core` (`Engine`, `routerDelegate`,
`routeInformationParser`) stay in the Flutter layer on purpose; call
`WidgetsFlutterBinding.ensureInitialized()` in your app.

## Quick start

```dart
final count = 0.obs;

final worker = ever(count, (value) => print('count: $value'));

count.value = 1; // count: 1
count.value++;   // count: 2
worker.dispose();
```

Reading `count.value` inside an observer registers the observable with
`RxInterface.proxy`:

```dart
final observer = RxNotifier<int>();
final value = RxInterface.notifyChildren(observer, () => count.value);
```

## Observables

```dart
final name = 'John'.obs;          // RxString
final age = 25.obs;               // RxInt
final ratio = 0.5.obs;            // RxDouble
final enabled = true.obs;         // RxBool
final user = User('John').obs;    // Rx<User>
final maybe = Rxn<String>();      // nullable

name.value = 'Roi';
name('Roi');                      // callable shorthand
user.update((u) => u!.rename('Roi'));
name.refresh();                   // notify even if the value is unchanged
name.trigger('Roi');              // notify the listeners anyway
```

`value = x` only notifies when the value changes. `refresh`, `trigger` and
`update` cover the cases where it should notify anyway.

## Workers

| Worker | Calls the callback |
| --- | --- |
| `ever` | on every change, while the condition holds |
| `once` | on the first change that passes the condition |
| `interval` | once after the delay, ignoring changes in between |
| `debounce` | after the changes stop for the given duration |
| `everAll` | like `ever`, for several observables |

```dart
final search = ''.obs;

final worker = debounce(
  search,
  (text) => print('search for $text'),
  time: const Duration(milliseconds: 300),
);

worker.dispose();
```

Several workers of one controller can be released together:

```dart
late final Workers _workers;

@override
void onInit() {
  _workers = Workers([
    ever(count, (value) => print('$value')),
    debounce(search, (text) => lookup(text)),
  ]);
}

@override
void onClose() {
  _workers.dispose();
  super.onClose();
}
```

Workers are silent by default. To see their diagnostics:

```dart
RxLogger.logger = print;
```

## Reactive collections

`RxList`, `RxMap` and `RxSet` implement the standard `List`, `Map` and `Set`
interfaces and notify once per mutation.

```dart
final items = <String>[].obs;
items.add('first');                  // one notification
items.addAll(['second', 'third']);   // one notification

final settings = <String, bool>{}.obs;
settings['dark'] = true;

final tags = <String>{}.obs;
tags.add('dart');
```

## Streams

`GetStream` is the primitive under every `Rx`: a synchronous, zero-buffer
stream for one producer and many listeners.

```dart
final stream = GetStream<int>();
final subscription = stream.listen(
  (value) => print(value),
  onError: (Object error) => print('error: $error'),
  cancelOnError: true,
);

stream.add(1);
stream.addError('boom');
await subscription.cancel();
```

Listeners may subscribe or cancel from inside a callback; the change is queued
and applied right after the current notification, so there is no re-entrancy or
asynchronous gap.

`GetStream.stream` returns a standard `Stream` view when an API expects one.

## Repository layout

- `lib/getxm_rx.dart` — the single entry point.
- `lib/src/get_core` — the merged Get core (`Get`, `GetInterface`, logging,
  `SmartManagement`, typedefs).
- `lib/src/rx_stream`, `lib/src/rx_types`, `lib/src/rx_typedefs`,
  `lib/src/rx_workers` — the reactive layer.
- `example/` — runnable Flutter demo app (see *Example* above).
- `.github/workflows/dart.yml` — CI: format, analyze, test.

## What changed compared to the original code

- `get_core` is merged as `lib/src/get_core` in pure Dart: `Engine`, the
  router fields and the `kDebugMode` import were dropped (see *Get core*).
- `rx_workers` no longer imports `get_core`; `Get.log` was replaced by the
  optional `RxLogger.logger`.
- `GetStream` no longer switches to `Future.delayed(Duration.zero)` when a
  listener is added or removed during a notification. A small pending queue
  keeps ordering and removes the extra event-loop turn per subscription.
- `GetStream.length` is now non-nullable, `hasListeners` works after `close`,
  and `close` is idempotent.
- `NotifyManager` creates the stream and the subscription map lazily; a value
  that nobody listens to allocates neither.
- `RxList` mutators (`remove`, `removeAt`, `removeLast`, `insert`, `setAll`,
  `setRange`, `fillRange`, `replaceRange`, `shuffle`) delegate to the inner
  list and notify once. `operator +` no longer notifies twice.
- `RxMap.remove` no longer notifies when the key is absent, `RxSet.add` no
  longer notifies for a duplicate, and `RxMap[key]` returns `null` for a key
  of the wrong type instead of throwing.
- `MiniStream`/`FastList` are array-backed, and closing a stream no longer
  corrupts the list.
- `interval` and `debounce` workers cancel their timers on `dispose`.

## Tests

```bash
dart test
```

## License

MIT
