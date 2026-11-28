import 'dart:async';

import 'package:getxm_rx/getxm_rx.dart';
import 'package:test/test.dart';

void main() {
  group('Rx value', () {
    test('holds its value and supports the numeric operators', () {
      final count = 0.obs;
      expect(count.value, 0);
      count.value = 1;
      expect(count.value, 1);
      expect((count + 1).value, 2);
    });

    test('notifies only when the value changes', () {
      final count = 0.obs;
      final seen = <int>[];
      final subscription = count.listen(seen.add);

      count.value = 0; // the first assignment always notifies
      count.value = 1;
      count.value = 1; // unchanged, ignored
      count.value = 2;

      expect(seen, [0, 1, 2]);
      unawaited(subscription.cancel());
    });

    test('refresh notifies even when the value is unchanged', () {
      final count = 0.obs;
      final seen = <int>[];
      count.listen(seen.add);

      count.value = 1;
      count.refresh();

      expect(seen, [1, 1]);
    });

    test('trigger repeats a value that did not change', () {
      final count = 1.obs;
      final seen = <int>[];
      count.listen(seen.add);

      count.value = 2;
      count.trigger(2);

      expect(seen, [2, 2]);
    });

    test('update mutates the value and notifies once', () {
      final list = Rx<List<int>>(<int>[1, 2]);
      final seen = <List<int>>[];
      list.listen(seen.add);

      list.update((value) => value!.add(3));

      expect(list.value, [1, 2, 3]);
      expect(seen, [
        [1, 2, 3],
      ]);
    });

    test('listenAndPump delivers the current value first', () {
      final count = 3.obs;
      final seen = <int>[];
      count.listenAndPump(seen.add);

      expect(seen, [3]);
    });

    test('close stops notifications and further updates', () {
      final count = 0.obs;
      var calls = 0;
      count.listen((_) => calls++);

      count.value = 1;
      count.close();
      count.value = 2;

      expect(calls, 1);
      expect(count.isClosed, isTrue);
    });

    test('bindStream mirrors an external stream', () async {
      final controller = StreamController<int>();
      final count = 0.obs;
      count.bindStream(controller.stream);

      controller.add(5);
      await Future<void>.delayed(Duration.zero);

      expect(count.value, 5);
      count.close();
      await controller.close();
    });

    test('notifyChildren records the observables it reads', () {
      final count = 0.obs;
      final observer = RxNotifier<int>();
      final seen = <int>[];
      observer.listen(seen.add);

      final value = RxInterface.notifyChildren(observer, () => count.value);
      count.value = 7;

      expect(value, 0);
      expect(observer.canUpdate, isTrue);
      expect(seen, [7]);
    });
  });

  group('Reactive collections', () {
    test('RxList notifies once per mutation', () {
      final list = <int>[1, 2].obs;
      var calls = 0;
      list.listen((_) => calls++);

      list.add(3);
      expect(calls, 1);
      list.removeAt(0);
      expect(calls, 2);
      list.removeLast();
      expect(calls, 3);
      list.clear();
      expect(calls, 4);

      expect(list, isEmpty);
    });

    test('RxList insert and setRange notify once', () {
      final list = <int>[1, 2, 3].obs;
      var calls = 0;
      list.listen((_) => calls++);

      list.insert(1, 9);
      list.setRange(0, 2, <int>[7, 8]);

      expect(calls, 2);
      expect(list, [7, 8, 2, 3]);
    });

    test('RxMap notifies once per mutation', () {
      final map = <String, int>{}.obs;
      var calls = 0;
      map.listen((_) => calls++);

      map['a'] = 1;
      map.addAll(<String, int>{'b': 2, 'c': 3});
      map.remove('missing'); // nothing changed, no notification

      expect(calls, 2);
      expect(map['b'], 2);
    });

    test('RxSet notifies on changes', () {
      final set = <int>{1}.obs;
      var calls = 0;
      set.listen((_) => calls++);

      set.add(2);
      set.remove(1);

      expect(calls, 2);
      expect(set, {2});
    });
  });

  group('Workers', () {
    test('ever calls back on every change until disposed', () {
      final count = 0.obs;
      final seen = <int>[];
      final worker = ever(count, seen.add);

      count.value = 1;
      count.value = 2;
      worker.dispose();
      count.value = 3;

      expect(seen, [1, 2]);
      expect(worker.disposed, isTrue);
    });

    test('everAll listens to several observables', () {
      final first = 0.obs;
      final second = 0.obs;
      final seen = <Object?>[];
      final worker = everAll(<RxInterface>[first, second], seen.add);

      first.value = 1;
      second.value = 2;
      worker.dispose();

      expect(seen, [1, 2]);
    });

    test('once calls back a single time', () {
      final count = 0.obs;
      final seen = <int>[];
      final worker = once(count, seen.add);

      count.value = 1;
      count.value = 2;

      expect(seen, [1]);
      expect(worker.disposed, isTrue);
    });

    test('once respects its condition', () {
      final count = 0.obs;
      final seen = <int>[];
      final worker = once(count, seen.add, condition: () => count.value > 1);

      count.value = 1;
      count.value = 2;

      expect(seen, [2]);
      worker.dispose();
    });

    test('interval ignores changes while the delay runs', () async {
      final count = 0.obs;
      final seen = <int>[];
      final worker = interval(
        count,
        seen.add,
        time: const Duration(milliseconds: 30),
      );

      count.value = 1;
      count.value = 2;
      await Future<void>.delayed(const Duration(milliseconds: 60));

      expect(seen, [1]);
      worker.dispose();
    });

    test('debounce emits only the last value', () async {
      final count = 0.obs;
      final seen = <int>[];
      final worker = debounce(
        count,
        seen.add,
        time: const Duration(milliseconds: 30),
      );

      count.value = 1;
      await Future<void>.delayed(const Duration(milliseconds: 15));
      count.value = 2;
      await Future<void>.delayed(const Duration(milliseconds: 60));

      expect(seen, [2]);
      worker.dispose();
    });

    test('disposing a debounce worker drops the pending call', () async {
      final count = 0.obs;
      final seen = <int>[];
      final worker = debounce(
        count,
        seen.add,
        time: const Duration(milliseconds: 30),
      );

      count.value = 1;
      worker.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 60));

      expect(seen, isEmpty);
    });

    test('workers log only when a logger is installed', () {
      final messages = <String>[];
      RxLogger.logger = messages.add;

      final worker = ever(0.obs, (_) {});
      worker.dispose();
      worker.dispose(); // logs "already disposed"
      RxLogger.logger = null;

      expect(messages, hasLength(2));
    });

    test('Workers disposes the group once', () {
      var changes = 0;
      final first = ever(0.obs, (_) => changes++);
      final second = ever(1.obs, (_) => changes++);

      Workers([first, second]).dispose();

      expect(first.disposed, isTrue);
      expect(second.disposed, isTrue);

      // A second dispose must not touch the workers again.
      Workers([first, second]).dispose();
      expect(changes, 0);
    });
  });

  group('GetStream', () {
    test('delivers synchronously and keeps the last value', () {
      final stream = GetStream<int>();
      final seen = <int>[];
      final subscription = stream.listen(seen.add);

      stream.add(1);
      stream.add(2);

      expect(seen, [1, 2]);
      expect(stream.value, 2);
      expect(stream.length, 1);

      unawaited(subscription.cancel());
      stream.add(3);

      expect(seen, [1, 2]);
      expect(stream.hasListeners, isFalse);
    });

    test('a listener can cancel another listener mid-notification', () {
      final stream = GetStream<int>();
      final seen = <String>[];
      late LightSubscription<int> second;

      stream.listen((_) {
        seen.add('first');
        unawaited(second.cancel());
      });
      second = stream.listen((_) => seen.add('second'));

      stream.add(1);
      stream.add(2);

      expect(seen, ['first', 'first']);
    });

    test('cancelOnError completes the subscription', () {
      final stream = GetStream<int>();
      final errors = <Object>[];
      var done = 0;

      stream.listen(
        (_) {},
        onError: (Object error) => errors.add(error),
        onDone: () => done++,
        cancelOnError: true,
      );
      stream.addError('boom');

      expect(errors, ['boom']);
      expect(done, 1);
      expect(stream.hasListeners, isFalse);
    });

    test('close completes every listener', () {
      final stream = GetStream<int>();
      var done = 0;
      stream.listen((_) {}, onDone: () => done++);

      stream.close();

      expect(done, 1);
      expect(stream.isClosed, isTrue);
      expect(stream.hasListeners, isFalse);
    });

    test('listen on a closed stream throws', () {
      final stream = GetStream<int>()..close();
      expect(() => stream.listen((_) {}), throwsStateError);
    });
  });

  group('MiniStream', () {
    test('delivers to its subscriptions and keeps the last value', () async {
      final stream = MiniStream<int>();
      final seen = <int>[];
      final subscription = stream.listen(seen.add);

      stream.add(1);
      expect(seen, [1]);
      expect(stream.value, 1);

      await subscription.cancel();
      stream.add(2);

      expect(seen, [1]);
      expect(stream.hasListeners, isFalse);
    });

    test('close calls onDone once', () {
      final stream = MiniStream<int>();
      var done = 0;
      stream.listen((_) {}, onDone: () => done++);

      stream.close();

      expect(done, 1);
      expect(stream.isClosed, isTrue);
    });
  });
}
