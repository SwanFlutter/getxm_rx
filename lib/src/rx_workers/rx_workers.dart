import 'dart:async';

import '../rx_typedefs/rx_typedefs.dart';
import '../rx_types/rx_types.dart';
import 'utils/debouncer.dart';

/// The callback every worker calls with the new value.
typedef WorkerCallback<T> = void Function(T data);

bool _conditional(dynamic condition) {
  if (condition == null) return true;
  if (condition is bool) return condition;
  if (condition is Condition) return condition();
  return true;
}

/// Diagnostics for [Worker]s.
///
/// Workers are silent by default: nothing is formatted and nothing is
/// allocated unless a logger is installed.
///
/// ```dart
/// RxLogger.logger = print;
/// ```
class RxLogger {
  RxLogger._();

  /// Receives worker log messages. `null` (the default) disables logging.
  static void Function(String message)? logger;

  static void log(String message) => logger?.call(message);
}

/// Calls [callback] every time [listener] changes, while [condition] holds.
///
/// ```
/// final count = 0.obs;
/// final worker = ever(count, (value) {
///   print('counter changed to: $value');
///   if (value == 10) worker.dispose();
/// }, condition: () => count.value > 5);
/// ```
Worker ever<T>(
  RxInterface<T> listener,
  WorkerCallback<T> callback, {
  dynamic condition = true,
  Function? onError,
  void Function()? onDone,
  bool? cancelOnError,
}) {
  final sub = listener.listen(
    (event) {
      if (_conditional(condition)) callback(event);
    },
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );
  return Worker(sub.cancel, '[ever]');
}

/// Like [ever], but for several [listeners] at once.
///
/// [condition] and [callback] are shared, and disposing the returned [Worker]
/// cancels every subscription.
Worker everAll(
  List<RxInterface> listeners,
  WorkerCallback callback, {
  dynamic condition = true,
  Function? onError,
  void Function()? onDone,
  bool? cancelOnError,
}) {
  final subscriptions = <StreamSubscription>[];
  for (final listener in listeners) {
    subscriptions.add(
      listener.listen(
        (event) {
          if (_conditional(condition)) callback(event);
        },
        onError: onError,
        onDone: onDone,
        cancelOnError: cancelOnError,
      ),
    );
  }

  Future<void> cancel() async {
    for (final subscription in subscriptions) {
      await subscription.cancel();
    }
  }

  return Worker(cancel, '[everAll]');
}

/// Calls [callback] the first time [condition] holds, then disposes itself.
///
/// ```
/// final count = 0.obs;
/// final worker = once(count, (value) {
///   print('counter reached $value');
/// }, condition: () => count.value > 2);
/// ```
Worker once<T>(
  RxInterface<T> listener,
  WorkerCallback<T> callback, {
  dynamic condition = true,
  Function? onError,
  void Function()? onDone,
  bool? cancelOnError,
}) {
  late final Worker ref;
  late final StreamSubscription<T> sub;
  sub = listener.listen(
    (event) {
      if (!_conditional(condition)) return;
      ref.dispose();
      callback(event);
    },
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );
  ref = Worker(sub.cancel, '[once]');
  return ref;
}

/// Calls [callback] with the first value that changed after [time] passed.
///
/// Values emitted while the delay is running are ignored. The pending timer is
/// cancelled when the returned [Worker] is disposed.
Worker interval<T>(
  RxInterface<T> listener,
  WorkerCallback<T> callback, {
  Duration time = const Duration(seconds: 1),
  dynamic condition = true,
  Function? onError,
  void Function()? onDone,
  bool? cancelOnError,
}) {
  Timer? timer;
  var pending = false;
  final sub = listener.listen(
    (event) {
      if (pending || !_conditional(condition)) return;
      pending = true;
      timer = Timer(time, () {
        timer = null;
        pending = false;
        callback(event);
      });
    },
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );
  return Worker(() {
    timer?.cancel();
    timer = null;
    return sub.cancel();
  }, '[interval]');
}

/// Calls [callback] with the last value once [time] passed without a change.
///
/// Useful for search fields: the callback runs after the user stops typing.
/// The pending timer is cancelled when the returned [Worker] is disposed.
Worker debounce<T>(
  RxInterface<T> listener,
  WorkerCallback<T> callback, {
  Duration? time,
  Function? onError,
  void Function()? onDone,
  bool? cancelOnError,
}) {
  final debouncer = Debouncer(delay: time ?? const Duration(milliseconds: 800));
  final sub = listener.listen(
    (event) {
      debouncer(() => callback(event));
    },
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );
  return Worker(() {
    debouncer.cancel();
    return sub.cancel();
  }, '[debounce]');
}

/// A group of [Worker]s that can be disposed together.
///
/// Handy when a controller starts several workers: keep them in one place and
/// release all of them from `onClose()`.
///
/// ```
/// late final Workers _workers;
///
/// @override
/// void onInit() {
///   _workers = Workers([
///     ever(count, (value) => print('$value')),
///     debounce(query, (value) => search(value), time: const Duration(seconds: 1)),
///   ]);
/// }
///
/// @override
/// void onClose() {
///   _workers.dispose();
///   super.onClose();
/// }
/// ```
class Workers {
  Workers(this.workers);

  /// The workers owned by this group.
  final List<Worker> workers;

  /// Disposes every worker that is still alive. Calling it twice is a no-op.
  void dispose() {
    for (final worker in workers) {
      if (!worker.disposed) worker.dispose();
    }
  }
}

/// The handle of a worker created by [ever], [once], [interval], [debounce]
/// or [everAll].
class Worker {
  Worker(this.worker, this.type);

  /// Cancels the subscription(s) of this worker.
  final Future<void> Function() worker;

  /// The kind of worker: `[ever]`, `[once]`, `[interval]`, ...
  final String type;

  bool _disposed = false;

  bool get disposed => _disposed;

  void _log(String message) {
    final logger = RxLogger.logger;
    if (logger != null) logger('$runtimeType $type $message');
  }

  /// Cancels the worker. Calling it twice is a no-op.
  void dispose() {
    if (_disposed) {
      _log('already disposed');
      return;
    }
    _disposed = true;
    worker();
    _log('disposed');
  }

  /// Shortcut for [dispose], so a worker can be called like a function.
  void call() => dispose();
}
