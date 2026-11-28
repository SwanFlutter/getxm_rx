part of 'rx_stream.dart';

/// A subscription of a [MiniStream].
class MiniSubscription<T> {
  const MiniSubscription(
    this.data,
    this.onError,
    this.onDone,
    this.cancelOnError,
    this.listener,
  );

  final OnData<T> data;
  final Function? onError;
  final Callback? onDone;
  final bool cancelOnError;
  final FastList<T> listener;

  Future<void> cancel() async => listener.removeListener(this);
}

/// A small broadcast stream that keeps its last value.
///
/// `Rx` uses [GetStream]; this one keeps the subscription-object API for code
/// that relied on it.
class MiniStream<T> {
  /// The subscriptions of this stream.
  FastList<T> listenable = FastList<T>();

  late T _value;

  /// The last value added through [add].
  T get value => _value;
  set value(T val) => add(val);

  bool _isClosed = false;

  /// Whether [close] has been called.
  bool get isClosed => _isClosed;

  /// Number of active subscriptions.
  int get length => listenable.length;

  /// Whether this stream has subscriptions.
  bool get hasListeners => listenable.isNotEmpty;

  /// Pushes [event] to every subscription and stores it in [value].
  void add(T event) {
    _value = event;
    listenable._notifyData(event);
  }

  /// Pushes [error] to every subscription.
  void addError(Object error, [StackTrace? stackTrace]) {
    listenable._notifyError(error, stackTrace);
  }

  /// Subscribes [onData] to this stream.
  MiniSubscription<T> listen(
    OnData<T> onData, {
    Function? onError,
    Callback? onDone,
    bool? cancelOnError,
  }) {
    if (_isClosed) {
      throw StateError('Cannot listen to a closed MiniStream.');
    }
    final subscription = MiniSubscription<T>(
      onData,
      onError,
      onDone,
      cancelOnError ?? false,
      listenable,
    );
    listenable.addListener(subscription);
    return subscription;
  }

  /// Drops every subscription after calling their `onDone`.
  void close() {
    if (_isClosed) {
      throw StateError('You cannot close a closed MiniStream.');
    }
    _isClosed = true;
    listenable._notifyDone();
    listenable.clear();
  }
}

/// A list of [MiniSubscription]s: appends and notifications are O(1) per
/// element on a single growable array (the original walked a linked list to
/// compute `length`).
class FastList<T> {
  final List<MiniSubscription<T>> _elements = <MiniSubscription<T>>[];

  void _notifyData(T data) {
    for (var i = 0; i < _elements.length; i++) {
      _elements[i].data(data);
    }
  }

  void _notifyDone() {
    for (var i = 0; i < _elements.length; i++) {
      _elements[i].onDone?.call();
    }
  }

  void _notifyError(Object error, [StackTrace? stackTrace]) {
    for (var i = 0; i < _elements.length; i++) {
      final onError = _elements[i].onError;
      if (onError == null) continue;
      if (stackTrace != null) {
        onError(error, stackTrace);
      } else {
        onError(error);
      }
    }
  }

  /// Whether this list has no subscription.
  bool get isEmpty => _elements.isEmpty;

  /// Whether this list has at least one subscription.
  bool get isNotEmpty => _elements.isNotEmpty;

  /// Number of subscriptions.
  int get length => _elements.length;

  /// Adds [data] to the list.
  void addListener(MiniSubscription<T> data) => _elements.add(data);

  /// Whether [element] is subscribed.
  bool contains(MiniSubscription<T> element) => _elements.contains(element);

  /// Removes [element] from the list.
  void removeListener(MiniSubscription<T> element) => _elements.remove(element);

  /// Removes every subscription.
  void clear() => _elements.clear();
}
