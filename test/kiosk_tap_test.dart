import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodorder/app/widget/KioskTap.dart';

void main() {
  testWidgets('device mode controls whether a list drag also taps the item',
      (tester) async {
    final quick = ValueNotifier(true);
    addTearDown(quick.dispose);
    var taps = 0;
    const target = Key('target');
    await tester.pumpWidget(MaterialApp(
      home: KioskTapSettings(
        quickTapEnabled: quick,
        child: ListView(children: [
          KioskTap(
            key: target,
            debounceDuration: Duration.zero,
            onTap: () => taps++,
            child: const SizedBox(height: 300),
          ),
          const SizedBox(height: 1500),
        ]),
      ),
    ));

    await tester.drag(find.byKey(target), const Offset(0, -50));
    expect(taps, 1);

    quick.value = false;
    await tester.pumpAndSettle();
    await tester.drag(find.byKey(target), const Offset(0, -50));
    expect(taps, 1);
    await tester.pumpAndSettle();

    final gesture =
        await tester.startGesture(tester.getCenter(find.byKey(target)));
    expect(taps, 1);
    await gesture.up();
    expect(taps, 2);
  });
}
