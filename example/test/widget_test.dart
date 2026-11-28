import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:getxm_rx_example/main.dart';

void main() {
  testWidgets('counter demo updates through the Rx pipeline', (tester) async {
    await tester.pumpWidget(const GetxmRxExampleApp());
    await tester.pumpAndSettle();

    expect(find.text('0'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.add));
    await tester.pump();

    expect(find.text('1'), findsOneWidget);
    expect(
      find.text('once: first change was 1, worker disposed itself'),
      findsOneWidget,
    );

    await tester.tap(find.byType(Switch));
    await tester.pump();
    expect(find.byType(Switch), findsOneWidget);
  });
}
