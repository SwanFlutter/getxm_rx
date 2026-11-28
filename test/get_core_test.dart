import 'dart:async';

import 'package:getxm_rx/getxm_rx.dart';
import 'package:test/test.dart';

void main() {
  group('Get core', () {
    final originalLog = Get.log;
    final originalIsLogEnable = Get.isLogEnable;
    final originalSmartManagement = Get.smartManagement;

    tearDown(() {
      Get.log = originalLog;
      Get.isLogEnable = originalIsLogEnable;
      Get.smartManagement = originalSmartManagement;
    });

    test('exposes the GetX core defaults', () {
      expect(Get.smartManagement, SmartManagement.full);
      // Tests never run in product mode, so logging is enabled.
      expect(Get.isLogEnable, isTrue);
      expect(Get.log, same(defaultLogWriterCallback));
    });

    test('the log writer can be replaced', () {
      final messages = <String>[];
      Get.log = (text, {bool isError = false}) => messages.add(text);

      Get.log('hello');

      expect(messages, ['hello']);
    });

    test('SmartManagement is configurable', () {
      Get.smartManagement = SmartManagement.keepFactory;
      expect(Get.smartManagement, SmartManagement.keepFactory);
    });

    test('typedefs and ambiguate work', () {
      int updater() => 42;
      final ValueUpdater<int> typedUpdater = updater;
      expect(typedUpdater(), 42);

      final int? value = ambiguate<int>(7);
      expect(value, 7);
      expect(ambiguate<int>(null), isNull);
    });
  });

  group('0.2.0 fixes', () {
    test('RxSet.add does not notify for a duplicate', () {
      final set = <int>{1}.obs;
      var calls = 0;
      set.listen((_) => calls++);

      expect(set.add(1), isFalse); // already present
      expect(calls, 0);

      expect(set.add(2), isTrue);
      expect(calls, 1);
    });

    test('RxMap returns null for a key of the wrong type', () {
      final map = <String, int>{'a': 1}.obs;
      // The unrelated-type lookup is exactly what used to throw.
      // ignore: collection_methods_unrelated_type
      expect(map[42], isNull);
      expect(map['a'], 1);
    });

    test(
      'close on an unlistened Rx allocates no stream; late listen throws',
      () {
        final count = 0.obs;
        count.close();

        expect(count.isClosed, isTrue);
        expect(() => count.listen((_) {}), throwsStateError);
        count.value = 1; // ignored after close
        expect(count.value, 0);
      },
    );

    test('bool toggles notify through the value setter', () {
      final flag = true.obs;
      final seen = <bool>[];
      final subscription = flag.listen(seen.add);

      flag.toggle();
      expect(seen, [false]);
      expect(flag.value, isFalse);

      final nullable = RxnBool(true);
      nullable.toggle();
      expect(nullable.value, isFalse);

      final empty = RxnBool();
      expect(empty.toggle(), isNull); // null stays null, no notification

      unawaited(subscription.cancel());
    });
  });
}
