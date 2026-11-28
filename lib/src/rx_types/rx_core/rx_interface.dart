part of '../rx_types.dart';

/// The contract every reactive (Rx) type implements.
///
/// `_RxImpl<T>`, [RxNotifier] and the observers of the host framework talk to
/// values through this interface.
abstract class RxInterface<T> {
  static RxInterface? proxy;

  bool get canUpdate;

  /// Adds a listener to the inner stream.
  void addListener(GetStream<T> rxGetx);

  /// Closes the Rx variable and releases its listeners.
  void close();

  /// Calls `onData` with the current value, whenever it changes.
  StreamSubscription<T> listen(
    void Function(T event) onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  });

  /// Runs [builder] with [observer] as the active proxy and checks that at
  /// least one observable was read inside it.
  static T notifyChildren<T>(RxNotifier observer, T Function() builder) {
    final oldObserver = RxInterface.proxy;
    RxInterface.proxy = observer;
    final result = builder();
    if (!observer.canUpdate) {
      RxInterface.proxy = oldObserver;
      throw StateError("""
      [get_rx] the improper use of a reactive builder was detected.
      You should only use an observer for the specific widget that will be
      updated. If you are seeing this error, you probably did not insert any
      observable variables into it, or read them outside the scope the observer
      considers suitable for an update (for example observer => HeavyWidget =>
      variableObservable). Wrap each widget that needs to update in its own
      observer.
      """);
    }
    RxInterface.proxy = oldObserver;
    return result;
  }
}
