part of 'rx_stream.dart';

/// The lightest way to work with events in Dart.
///
/// The syntax mirrors a `StreamController`, but events are delivered to plain
/// callbacks, synchronously, without buffering, microtask scheduling or an
/// object per event. That is what makes it cheap enough to sit under every
/// single `Rx` value.
///
/// [add] pushes a value to the listeners, [addError] pushes an error and
/// [close] completes them. [value] always holds the last event.
///
/// Unlike the original implementation, listeners that subscribe or cancel from
/// inside a callback are handled by a small queue instead of an asynchronous
/// hop, so a notification never pays for a timer or a microtask.
class GetStream<T> {
  GetStream({this.onListen, this.onPause, this.onResume, this.onCancel});

  void Function()? onListen;
  void Function()? onPause;
  void Function()? onResume;
  FutureOr<void> Function()? onCancel;

  final List<LightSubscription<T>> _listeners = <LightSubscription<T>>[];

  // Structural changes requested while events are being delivered are queued,
  // so the listener list is never modified during iteration.
  List<LightSubscription<T>>? _pendingAdditions;
  List<LightSubscription<T>>? _pendingRemovals;
  int _notifyDepth = 0;

  T? _value;

  /// The last value pushed through this stream.
  T? get value => _value;

  bool _isClosed = false;

  /// Whether [close] has been called.
  bool get isClosed => _isClosed;

  /// Number of active listeners.
  int get length => _listeners.length;

  /// Whether this stream has listeners.
  bool get hasListeners => _listeners.isNotEmpty;

  Stream<T>? _stream;

  /// A [Stream] view of this stream, created once and reused.
  Stream<T> get stream => _stream ??= GetStreamTransformation<T>(this);

  void addSubscription(LightSubscription<T> subs) {
    if (_isClosed) return;
    if (_notifyDepth > 0) {
      (_pendingAdditions ??= <LightSubscription<T>>[]).add(subs);
    } else {
      _listeners.add(subs);
    }
  }

  bool removeSubscription(LightSubscription<T> subs) {
    if (_notifyDepth > 0) {
      (_pendingRemovals ??= <LightSubscription<T>>[]).add(subs);
      return true;
    }
    return _listeners.remove(subs);
  }

  /// Pushes [event] to every listener and stores it in [value].
  void add(T event) {
    assert(!_isClosed, 'You cannot add events to a closed GetStream.');
    if (_isClosed) return;
    _value = event;
    _notifyData(event);
  }

  /// Pushes [error] to every listener.
  void addError(Object error, [StackTrace? stackTrace]) {
    assert(!_isClosed, 'You cannot add errors to a closed GetStream.');
    if (_isClosed) return;
    _notifyError(error, stackTrace);
  }

  /// Completes every listener with its `onDone` callback and closes the stream.
  void close() {
    assert(!_isClosed, 'You cannot close a closed GetStream.');
    if (_isClosed) return;
    final listeners = List<LightSubscription<T>>.of(_listeners);
    _isClosed = true;
    for (var i = 0; i < listeners.length; i++) {
      final sub = listeners[i];
      if (sub._isPaused || sub._isDisposed) continue;
      sub._isDisposed = true;
      sub._onDone?.call();
    }
    _listeners.clear();
    _pendingAdditions = null;
    _pendingRemovals = null;
    _value = null;
  }

  /// Subscribes [onData] to this stream.
  LightSubscription<T> listen(
    void Function(T event) onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    if (_isClosed) {
      throw StateError('Cannot listen to a closed GetStream.');
    }
    final subs =
        LightSubscription<T>(
            this,
            onPause: onPause,
            onResume: onResume,
            onCancel: onCancel,
          )
          ..onData(onData)
          ..onError(onError)
          ..onDone(onDone)
          ..cancelOnError = cancelOnError;
    addSubscription(subs);
    onListen?.call();
    return subs;
  }

  void _notifyData(T data) {
    _forEachListener((sub) => sub._data?.call(data));
  }

  void _notifyError(Object error, StackTrace? stackTrace) {
    _forEachListener((sub) {
      final onError = sub._onError;
      if (onError != null) {
        if (stackTrace != null) {
          onError(error, stackTrace);
        } else {
          onError(error);
        }
      }
      if (sub.cancelOnError ?? false) {
        sub._isPaused = true;
        sub._onDone?.call();
        sub.cancel();
      }
    });
  }

  void _forEachListener(void Function(LightSubscription<T> sub) action) {
    final listeners = _listeners;
    if (listeners.isEmpty) return;
    _notifyDepth++;
    try {
      for (var i = 0; i < listeners.length; i++) {
        final sub = listeners[i];
        if (sub._isPaused || sub._isDisposed) continue;
        action(sub);
      }
    } finally {
      _notifyDepth--;
      if (_notifyDepth == 0) _flushPending();
    }
  }

  void _flushPending() {
    final additions = _pendingAdditions;
    if (additions != null) {
      _pendingAdditions = null;
      _listeners.addAll(additions);
    }
    final removals = _pendingRemovals;
    if (removals != null) {
      _pendingRemovals = null;
      for (final sub in removals) {
        _listeners.remove(sub);
      }
    }
  }
}

/// The [Stream] view of a [GetStream], returned by [GetStream.stream].
class GetStreamTransformation<T> extends Stream<T> {
  GetStreamTransformation(this._source);

  final GetStream<T> _source;

  @override
  LightSubscription<T> listen(
    void Function(T event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    if (_source.isClosed) {
      throw StateError('Cannot listen to a closed GetStream.');
    }
    final subs = LightSubscription<T>(_source)
      ..onData(onData)
      ..onError(onError)
      ..onDone(onDone)
      ..cancelOnError = cancelOnError;
    _source.addSubscription(subs);
    _source.onListen?.call();
    return subs;
  }
}

/// A single subscription to a [GetStream].
class LightSubscription<T> implements StreamSubscription<T> {
  LightSubscription(this._stream, {this.onPause, this.onResume, this.onCancel});

  final GetStream<T> _stream;

  /// Called when this subscription is paused.
  final void Function()? onPause;

  /// Called when this subscription is resumed.
  final void Function()? onResume;

  /// Called when this subscription is cancelled.
  final FutureOr<void> Function()? onCancel;

  /// Whether an error completes this subscription.
  bool? cancelOnError;

  OnData<T>? _data;
  Function? _onError;
  Callback? _onDone;
  bool _isPaused = false;
  bool _isDisposed = false;

  @override
  void onData(void Function(T data)? handleData) => _data = handleData;

  @override
  void onError(Function? handleError) => _onError = handleError;

  @override
  void onDone(void Function()? handleDone) => _onDone = handleDone;

  @override
  Future<void> cancel() {
    if (_isDisposed) return Future<void>.value();
    _isDisposed = true;
    _stream.removeSubscription(this);
    onCancel?.call();
    return Future<void>.value();
  }

  @override
  void pause([Future<void>? resumeSignal]) {
    if (_isPaused || _isDisposed) return;
    _isPaused = true;
    onPause?.call();
    resumeSignal?.whenComplete(resume);
  }

  @override
  void resume() {
    if (!_isPaused || _isDisposed) return;
    _isPaused = false;
    onResume?.call();
  }

  @override
  bool get isPaused => _isPaused;

  @override
  Future<E> asFuture<E>([E? futureValue]) => Future<E>.value(futureValue);
}
