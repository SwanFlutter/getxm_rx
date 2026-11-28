part of '../rx_types.dart';

/// The value container shared by every Rx type.
///
/// It stores the current value, decides when a change is worth notifying and
/// pushes the new value to the listeners of the inner [GetStream].
mixin RxObjectMixin<T> on NotifyManager<T> {
  late T _value;

  /// `true` until the first assignment.
  bool firstRebuild = true;

  /// `true` if the last assignment reached the stream.
  bool sentToStream = false;

  /// Pushes the current [value] to the listeners, even if it did not change.
  ///
  /// Useful for custom types that are mutated in place:
  /// ```
  /// final person = Person(name: 'John').obs;
  /// person.value.name = 'Roi';
  /// person.refresh();
  /// ```
  void refresh() {
    if (isClosed) return;
    final currentValue = value;
    _subject?.add(currentValue);
  }

  /// Makes this Rx look like a function, so `rx(someValue)` assigns.
  ///
  /// ```
  /// TextField(onChanged: myText); // myText is an RxString
  /// ```
  T call([T? v]) {
    if (v != null) {
      value = v;
    }
    return value;
  }

  /// Same as `toString()` but using a getter.
  String get string => value.toString();

  @override
  String toString() => value.toString();

  /// Returns the json representation of `value`.
  dynamic toJson() => value;

  /// Compares against the raw value or another Rx wrapping it.
  @override
  // ignore: avoid_equals_and_hash_code_on_mutable_classes
  bool operator ==(Object o) {
    if (o is T) return value == o;
    if (o is RxObjectMixin<T>) return value == o.value;
    return false;
  }

  @override
  // ignore: avoid_equals_and_hash_code_on_mutable_classes
  int get hashCode => _value.hashCode;

  /// Updates [value] and notifies the listeners, only if the value changed.
  set value(T val) {
    if (isClosed) return;
    sentToStream = false;
    if (_value == val && !firstRebuild) return;
    firstRebuild = false;
    _value = val;
    sentToStream = true;
    _subject?.add(_value);
  }

  /// Returns the current [value].
  T get value {
    final proxy = RxInterface.proxy;
    if (proxy != null) proxy.addListener(subject);
    return _value;
  }

  Stream<T> get stream => subject.stream;

  /// Like [listen], but delivers the current [value] first instead of waiting
  /// for the next change. Do not call it during a build.
  StreamSubscription<T> listenAndPump(
    void Function(T event) onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    final subscription = listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
    _subject?.add(_value);
    return subscription;
  }

  /// Mirrors an external [stream] into this Rx. Several sources are allowed.
  ///
  /// The subscriptions are cancelled by [close].
  void bindStream(Stream<T> stream) {
    final subscriptions =
        _subscriptions ??= <GetStream, List<StreamSubscription>>{};
    final listSubscriptions = subscriptions[subject] ??= <StreamSubscription>[];
    listSubscriptions.add(stream.listen((va) => value = va));
  }
}

/// The observer used by the host framework; it only needs the notifications.
class RxNotifier<T> = RxInterface<T> with NotifyManager<T>;

/// Holds the stream of an Rx and the subscriptions it owns.
///
/// Both are created on demand: an Rx that is never listened to allocates
/// neither a `GetStream` nor a map.
mixin NotifyManager<T> {
  GetStream<T>? _subject;

  /// The stream every listener of this Rx listens to.
  ///
  /// Created on first use; already closed when [close] ran before anyone
  /// listened, so late reads never see an open stream.
  GetStream<T> get subject {
    final subject = _subject;
    if (subject != null) return subject;
    final created = GetStream<T>();
    if (_isClosed) created.close();
    return _subject = created;
  }

  Map<GetStream, List<StreamSubscription>>? _subscriptions;

  bool _isClosed = false;

  /// Whether [close] has been called.
  bool get isClosed => _isClosed;

  bool get canUpdate => _subscriptions?.isNotEmpty ?? false;

  /// This is an internal method: it subscribes to changes on [rxGetx].
  void addListener(GetStream<T> rxGetx) {
    final subscriptions =
        _subscriptions ??= <GetStream, List<StreamSubscription>>{};
    if (subscriptions.containsKey(rxGetx)) return;
    final subs = rxGetx.listen((data) {
      if (!_isClosed) subject.add(data);
    });
    subscriptions[rxGetx] = <StreamSubscription>[subs];
  }

  StreamSubscription<T> listen(
    void Function(T) onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) =>
      subject.listen(
        onData,
        onError: onError,
        onDone: onDone,
        cancelOnError: cancelOnError ?? false,
      );

  /// Closes the subscriptions of this Rx and releases the resources.
  /// Calling it more than once is a no-op.
  void close() {
    if (_isClosed) return;
    _isClosed = true;
    final subscriptions = _subscriptions;
    if (subscriptions != null) {
      for (final list in subscriptions.values) {
        for (final subscription in list) {
          subscription.cancel();
        }
      }
      subscriptions.clear();
    }
    // Nothing was ever allocated and nobody can listen after [isClosed]:
    // closing a stream that does not exist would just allocate one.
    _subject?.close();
  }
}

/// Base Rx class that manages the stream logic of any type.
abstract class _RxImpl<T> extends RxNotifier<T> with RxObjectMixin<T> {
  _RxImpl(T initial) {
    _value = initial;
  }

  void addError(Object error, [StackTrace? stackTrace]) {
    if (isClosed) return;
    _subject?.addError(error, stackTrace);
  }

  Stream<R> map<R>(R Function(T? data) mapper) => stream.map(mapper);

  /// Updates the value with [fn] and notifies the listeners once.
  ///
  /// Makes sense for custom types:
  /// ```
  /// final person = Person(name: 'John').obs;
  /// person.update((p) => p.name = 'Roi');
  /// ```
  void update(void Function(T? val) fn) {
    if (isClosed) return;
    fn(_value);
    _subject?.add(_value);
  }

  /// Notifies the listeners even when the new value equals the current one.
  ///
  /// ```
  /// final secondsRx = RxInt();
  /// secondsRx.listen((value) => print('$value seconds set'));
  /// secondsRx.call(2);    // no notification, the value is the same
  /// secondsRx.trigger(2); // notifies anyway
  /// ```
  void trigger(T v) {
    if (isClosed) return;
    final wasFirstRebuild = firstRebuild;
    value = v;
    // If it was not the first rebuild, `value` already notified the listeners
    // when the value changed; only repeat it when it did not.
    if (!wasFirstRebuild && !sentToStream) {
      _subject?.add(v);
    }
  }
}

class RxBool extends Rx<bool> {
  RxBool(super.initial);

  @override
  String toString() => value ? 'true' : 'false';
}

class RxnBool extends Rx<bool?> {
  RxnBool([super.initial]);

  @override
  String toString() => '$value';
}

extension RxBoolExt on Rx<bool> {
  bool get isTrue => value;

  bool get isFalse => !isTrue;

  bool operator &(bool other) => other && value;

  bool operator |(bool other) => other || value;

  bool operator ^(bool other) => !other == value;

  /// Toggles the bool [value] and notifies the listeners.
  // ignore: avoid_returning_this
  Rx<bool> toggle() {
    if (isClosed) return this;
    value = !_value;
    return this;
  }
}

extension RxnBoolExt on Rx<bool?> {
  bool? get isTrue => value;

  bool? get isFalse {
    if (value != null) return !isTrue!;
    return null;
  }

  bool? operator &(bool other) {
    if (value != null) return other && value!;
    return null;
  }

  bool? operator |(bool other) {
    if (value != null) return other || value!;
    return null;
  }

  bool? operator ^(bool other) => !other == value;

  /// Toggles a non-null bool [value] and notifies the listeners.
  // ignore: avoid_returning_this
  Rx<bool?>? toggle() {
    if (isClosed || _value == null) return null;
    value = !_value!;
    return this;
  }
}

/// Wrapper for custom types, for example `User().obs`.
class Rx<T> extends _RxImpl<T> {
  Rx(super.initial);

  @override
  dynamic toJson() {
    try {
      return (value as dynamic)?.toJson();
    } on Exception catch (_) {
      throw '$T has no method [toJson]';
    }
  }
}

class Rxn<T> extends Rx<T?> {
  Rxn([super.initial]);

  @override
  dynamic toJson() {
    try {
      return (value as dynamic)?.toJson();
    } on Exception catch (_) {
      throw '$T has no method [toJson]';
    }
  }
}

extension StringExtension on String {
  /// Returns a `RxString` with [this] `String` as initial value.
  RxString get obs => RxString(this);
}

extension IntExtension on int {
  /// Returns a `RxInt` with [this] `int` as initial value.
  RxInt get obs => RxInt(this);
}

extension DoubleExtension on double {
  /// Returns a `RxDouble` with [this] `double` as initial value.
  RxDouble get obs => RxDouble(this);
}

extension BoolExtension on bool {
  /// Returns a `RxBool` with [this] `bool` as initial value.
  RxBool get obs => RxBool(this);
}

extension RxT<T> on T {
  /// Returns a `Rx` instance with [this] `T` as initial value.
  Rx<T> get obs => Rx<T>(this);
}
