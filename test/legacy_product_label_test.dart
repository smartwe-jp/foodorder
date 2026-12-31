import 'package:flutter/material.dart';
import 'package:flutter_auto_size_text/flutter_auto_size_text.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodorder/app/controllers/machine_info.dart';
import 'package:foodorder/app/modules/settlement/controllers/settlement_controller_printer_extension.dart';
import 'package:foodorder/app/modules/settlement/views/product_label.dart';
import 'package:foodorder/app/services/print_failed_service.dart';
import 'package:get/get.dart';

class _OfflinePrintService extends PrintFailedService {
  @override
  Future<void> init() async {}
}

void main() {
  testWidgets('legacy labels preserve the three-column and stacked layouts',
      (tester) async {
    Get.put<PrintFailedService>(_OfflinePrintService());
    addTearDown(() => Get.reset());
    final printer = PrintService(MachineInfoController());
    const twoLines = ProductLabelData(
      name: '弁当\n大盛り',
      number: '12345',
      index: '12-3',
      orderType: OrderType.takeout,
      options: 'ソース',
      time: '10-08 12:30',
      qr: 'https://example.com/label-test',
    );
    const oneLine = ProductLabelData(
      name: '弁当',
      number: '12345',
      index: '12-3',
      orderType: OrderType.takeout,
      options: 'ソース',
      time: '10-08 12:30',
      qr: 'https://example.com/label-test',
    );
    final dividerTops = <double, double>{};
    for (final data in [ProductLabelData.sample, twoLines, oneLine]) {
      for (final size in ['375x375', '375x450']) {
        for (final width in [1080.0, 800.0]) {
          await tester.binding.setSurfaceSize(Size(width, 1920));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          await tester.pumpWidget(MaterialApp(
            home: Builder(builder: (context) {
              ScreenUtil.init(context, designSize: const Size(1080, 1920));
              return Center(
                  child: printer.buildProductLabel({'labelSize': size}, data));
            }),
          ));
          expect(tester.takeException(), isNull, reason: '$size on $width');
          if (size == '375x375') {
            final fields = find.descendant(
              of: find.byType(ThreeColumnLabelHeader),
              matching: find.byType(AutoSizeText),
            );
            expect(fields, findsNWidgets(3));
            final name = tester.widget<AutoSizeText>(fields.first);
            expect(name.maxLines, 3);
            expect(name.style!.fontSize, 32);
            final icon =
                tester.getRect(find.byIcon(Icons.shopping_bag_outlined));
            final title = tester.getRect(fields.first);
            final number = tester.getRect(fields.at(1));
            final index = tester.getRect(fields.at(2));
            expect(icon.width, 48);
            expect(icon.right, lessThan(title.left));
            expect(title.right, lessThanOrEqualTo(number.left + .001));
            expect(title.right, lessThanOrEqualTo(index.left + .001));
            expect(number.bottom, lessThanOrEqualTo(index.top + .001));
            continue;
          }
          final header = tester
              .widget<ProductLabelHeader>(find.byType(ProductLabelHeader));
          final top = tester.getTopLeft(find.byType(Divider)).dy;
          dividerTops[width] ??= top;
          expect(top, dividerTops[width]);
          final productName = header.title as AutoSizeText;
          expect(productName.style!.fontSize, 32);
          expect(productName.minFontSize, 28);
          expect(productName.maxLines, 2);
          expect(productName.overflow, TextOverflow.ellipsis);
          expect(header.numberSize, 44);
          expect(header.indexSize, 40);
          final title = tester.getRect(find.byWidget(header.title));
          expect(title.center.dy, closeTo(top - header.titleHeight! / 2, .001));
          if (data == oneLine) expect(title.height, lessThan(header.titleHeight!));
          expect(title.width,
              closeTo(tester.getSize(find.byWidget(header)).width, .001));
          for (final item in [
            find.byIcon(Icons.shopping_bag_outlined),
            find.text('# 12345'),
            find.text('12-3'),
          ]) {
            expect(tester.getRect(item).bottom, lessThanOrEqualTo(title.top));
          }
        }
      }
    }
  });
}
