import 'dart:async';

/// The function wrapper behind the `debounce()` worker.
///
/// It calls the action passed to [call] once [delay] has passed without
/// another call.
/// Example:
/// ```
/// final delayed = Debouncer(delay: const Duration(seconds: 1));
/// print('the next function will be called after 1 sec');
/// delayed(() => print('called after 1 sec'));
/// ```
class Debouncer {
  Debouncer({this.delay = const Duration(milliseconds: 800)});

  final Duration delay;
  Timer? _timer;

  void call(void Function() action) {
    _timer?.cancel();
    _timer = Timer(delay, action);
  }

  /// Whether the delayed call is still pending.
  bool get isRunning => _timer?.isActive ?? false;

  /// Cancels the pending call, if any.
  void cancel() {
    _timer?.cancel();
    _timer = null;
  }
}
