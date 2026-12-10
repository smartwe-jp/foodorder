import 'package:flutter/material.dart';
import 'package:barcode_widget/barcode_widget.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodorder/app/modules/settlement/views/product_label.dart';

void main() {
  test('existing and malformed settings retain legacy compatibility', () {
    expect(LabelPrintSettings.fromPrinter({}).isLegacy, isTrue);
    final invalid = LabelPrintSettings.fromPrinter(
        {'labelSize': 'bad', 'labelFontPreset': 'unknown'});
    expect(invalid.width, 300);
    expect(invalid.height, 225);
    expect(invalid.isLegacy, isTrue);
  });

  test('small fonts are 80 percent of standard and previous large migrates',
      () {
    final small = LabelPrintSettings.fromPrinter({'labelFontPreset': 'small'});
    final standard =
        LabelPrintSettings.fromPrinter({'labelFontPreset': 'standard'});
    expect(small.nameSize, closeTo(standard.nameSize * .8, .0001));
    expect(small.optionSize, closeTo(standard.optionSize * .8, .0001));
    expect(small.metadataSize, closeTo(standard.metadataSize * .8, .0001));
    expect(LabelPrintSettings.fromPrinter({'labelFontPreset': 'large'}).preset,
        'standard');
  });

  testWidgets(
      'all supported papers and presets render at print pixels with enlarged screen text',
      (tester) async {
    const sizes = [
      '460x225',
      '384x225',
      '300x225',
      '460x300',
      '384x300',
      '300x300',
      '460x375',
      '460x460',
      '384x375',
      '384x460',
      '300x375',
      '225x460'
    ];
    for (final size in sizes) {
      for (final preset in ['small', 'standard']) {
        for (final qr in [false, true]) {
          final settings = LabelPrintSettings.fromPrinter({
            'labelSize': size,
            'labelFontPreset': preset,
            'printOptionCode': qr,
            'direction': 1
          });
          final key = GlobalKey();
          await tester.pumpWidget(MaterialApp(
              home: MediaQuery(
                  data: const MediaQueryData(textScaler: TextScaler.linear(2)),
                  child: Center(
                      child: RepaintBoundary(
                          key: key,
                          child: ProductLabel(
                              settings: settings,
                              data: ProductLabelData.sample))))));
          expect(tester.takeException(), isNull,
              reason: '$size $preset qr=$qr');
          expect(find.byType(BarcodeWidget), qr ? findsOneWidget : findsNothing,
              reason: '$size $preset must follow printOptionCode');
          final boundary =
              key.currentContext!.findRenderObject() as RenderRepaintBoundary;
          final image =
              (await tester.runAsync(() => boundary.toImage(pixelRatio: 1)))!;
          expect(image.width, settings.width);
          expect(image.height, settings.height);
          image.dispose();
        }
      }
    }
  });

  testWidgets('QR follows the printer side with 36 print pixels below it',
      (tester) async {
    for (final size in ['300x225', '225x460']) {
      for (final side in [null, 'left', 'right']) {
        final label = ProductLabel(
            settings: LabelPrintSettings.fromPrinter({
              'labelSize': size, 'labelFontPreset': 'standard', 'labelQrSide': side,
            }),
            data: ProductLabelData.sample);
        await tester.pumpWidget(MaterialApp(home: Center(child: label)));
        final paper = tester.getRect(find.byWidget(label));
        final qr = tester.getRect(find.byType(BarcodeWidget));
        final header = tester.getRect(find.byType(ProductLabelHeader));
        final divider = tester.getRect(find.byType(Divider));
        expect(divider.top, closeTo(header.bottom, .001));
        expect(divider.height, 2);
        expect(header.top - paper.top, size == '225x460' ? 23 : 5);
        expect(paper.bottom - qr.bottom, closeTo(36, .001));
        expect(side == 'right' ? paper.right - qr.right : qr.left - paper.left,
            closeTo(6, .001));
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets('optional icon column precedes the complete original header on wide and narrow labels',
      (tester) async {
    for (final size in ['300x225', '225x460']) {
      for (final entry in {
        OrderType.takeout: Icons.shopping_bag_outlined,
        OrderType.pickup: Icons.shopping_bag_outlined,
        OrderType.delivery: Icons.delivery_dining_sharp,
        OrderType.shopin: null,
      }.entries) {
        await tester.pumpWidget(MaterialApp(home: Center(child: ProductLabel(
          settings: LabelPrintSettings.fromPrinter(
              {'labelSize': size, 'labelFontPreset': 'standard'}),
          data: ProductLabelData(name: '弁当', number: '12345', options: '',
              index: '2-1', time: '12:30', orderType: entry.key),
        ))));
        final number = find.text('# 12345');
        expect(number, findsOneWidget);
        final icon = entry.value;
        if (icon == null) {
          expect(find.byType(Icon), findsNothing);
          expect(tester.getRect(find.text('弁当')).left,
              tester.getRect(find.byType(ProductLabel)).left + 6);
        } else {
          final symbol = tester.widget<Icon>(find.byIcon(icon));
          final rect = tester.getRect(find.byIcon(icon));
          final title = tester.getRect(find.text('弁当'));
          final paper = tester.getRect(find.byType(ProductLabel));
          expect(rect.width, 48);
          expect(rect.bottom, closeTo(tester.getRect(find.byType(ProductLabelHeader)).bottom, .001));
          expect(rect.left, paper.left + 6);
          expect(rect.right, lessThan(tester.getRect(find.text('2-1')).left));
          expect(title.left - rect.right, closeTo(3, .001));
          expect(symbol.shadows, isNull);
          final orderNumber = tester.getRect(number);
          expect(rect.overlaps(orderNumber), isFalse);
          if (size == '225x460') {
            expect(orderNumber.bottom, lessThanOrEqualTo(title.top));
            expect(rect.right, lessThan(orderNumber.left));
          } else {
            expect(rect.right, lessThan(orderNumber.left));
          }
        }
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets('long preparation instructions warn when truncated',
      (tester) async {
    final label = ProductLabel(
        settings: LabelPrintSettings.fromPrinter(
            {'labelSize': '300x225', 'labelFontPreset': 'standard'}),
        data: ProductLabelData(
            name: '商品名' * 30,
            number: '12345',
            options: 'アレルギー対応・ソース別添え' * 30,
            index: '12-3',
            time: '10-08 12:30'));
    await tester.pumpWidget(MaterialApp(home: Center(child: label)));
    expect(tester.takeException(), isNull);
    expect(label.warnings.any((warning) => warning.contains('商品名')), isTrue);
    expect(label.warnings.any((warning) => warning.contains('オプション')), isTrue);
  });
}
