import 'package:flutter/material.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodorder/app/services/machine_runtime_service.dart';
import 'package:foodorder/app/widget/KioskTap.dart';
import 'package:foodorder/main.dart' show buildKioskContent;
import 'package:get/get.dart';

void main() {
  testWidgets(
      'kiosk builder preserves tap settings, loading and fixed text size',
      (tester) async {
    final runtime = Get.put(MachineRuntimeService());
    addTearDown(() => Get.reset());
    const target = Key('content');
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2)),
        child: Builder(builder: (context) => buildKioskContent(context, child)),
      ),
      home: const SizedBox(key: target),
    ));
    final context = tester.element(find.byKey(target));
    expect(MediaQuery.textScalerOf(context).scale(16), 16);
    expect(
        context.findAncestorWidgetOfExactType<FlutterEasyLoading>(), isNotNull);
    expect(context.getInheritedWidgetOfExactType<KioskTapSettings>()?.notifier,
        same(runtime.kioskQuickTapEnabled));
  });
}
