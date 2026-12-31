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

  test('small fonts respect the title minimum and previous large migrates',
      () {
    final small = LabelPrintSettings.fromPrinter({'labelFontPreset': 'small'});
    final standard =
        LabelPrintSettings.fromPrinter({'labelFontPreset': 'standard'});
    expect(small.nameSize, 24);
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

  testWidgets('all labels put the icon beside the numbers above the title',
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
          final orderNumber = tester.getRect(number);
          final index = tester.getRect(find.text('2-1'));
          expect(rect.left, paper.left + 6);
          expect(rect.right, lessThanOrEqualTo(orderNumber.left));
          expect(rect.right, lessThan(index.left));
          expect(symbol.shadows, isNull);
          expect(rect.bottom, lessThanOrEqualTo(title.top));
          expect(orderNumber.bottom, lessThanOrEqualTo(title.top));
          expect(index.bottom, lessThanOrEqualTo(title.top));
          expect(title.left, paper.left + 6);
          expect(title.right, paper.right - 6);
          expect(tester.widget<Text>(find.text('弁当')).maxLines, 2);
          expect(tester.widget<Text>(find.text('弁当')).style!.fontSize, 32);
          expect(tester.widget<Text>(number).style!.fontSize, 32);
          expect(tester.widget<Text>(find.text('2-1')).style!.fontSize, 32);
        }
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets('stacked header fits long numbers and two full-width title lines',
      (tester) async {
    for (final preset in ['small', 'standard']) {
      final settings = LabelPrintSettings.fromPrinter(
          {'labelSize': '225x460', 'labelFontPreset': preset});
      const data = ProductLabelData(
        name: '商品名\n二行目',
        number: '1234567890',
        index: '120-100',
        orderType: OrderType.takeout,
        options: '',
        time: '12:30',
      );
      await tester.pumpWidget(MaterialApp(
          home: Center(child: ProductLabel(settings: settings, data: data))));
      final number = tester.getRect(find.text('# ${data.number}'));
      final index = tester.getRect(find.text(data.index));
      final title = tester.getRect(find.text(data.name));
      expect(number.right, lessThanOrEqualTo(index.left + .001));
      expect(index.right, lessThanOrEqualTo(title.right + .001));
      expect(number.bottom, lessThanOrEqualTo(title.top));
      expect(index.bottom, lessThanOrEqualTo(title.top));
      expect(title.width, 213);
      expect(settings.nameSize, closeTo(preset == 'small' ? 24 : 32, .001));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('standard divider stays fixed for one and two title lines',
      (tester) async {
    for (final size in ['300x225', '300x375']) {
      for (final qr in [false, true]) {
        double? dividerTop;
        for (final name in ['弁当', '弁当\n大盛り', '商品名' * 30]) {
          final label = ProductLabel(
            settings: LabelPrintSettings.fromPrinter({
              'labelSize': size,
              'labelFontPreset': 'standard',
              'printOptionCode': qr,
            }),
            data: ProductLabelData(
              name: name,
              number: '12345',
              options: 'ソース',
              index: '12-3',
              time: '12:30',
              orderId: 'TEST-12345',
              shopName: 'テスト店舗',
              qr: 'https://example.com/label-test',
            ),
          );
          await tester.pumpWidget(MaterialApp(home: Center(child: label)));
          final top = tester.getTopLeft(find.byType(Divider)).dy;
          dividerTop ??= top;
          expect(top, dividerTop);
          final header = tester.widget<ProductLabelHeader>(
              find.byType(ProductLabelHeader));
          final title = tester.getRect(find.text(name));
          expect(title.center.dy, closeTo(top - header.titleHeight! / 2, .001));
          if (name == '弁当') expect(title.height, lessThan(header.titleHeight!));
          expect(find.text('ソース'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      }
    }
  });

  testWidgets('stacked titles respect the preset minimum before truncating at two lines',
      (tester) async {
    for (final preset in ['small', 'standard']) {
      final label = ProductLabel(
        settings: LabelPrintSettings.fromPrinter(
            {'labelSize': '300x225', 'labelFontPreset': preset}),
        data: ProductLabelData(
          name: '商品名' * 30,
          number: '12345',
          options: '',
          index: '12-3',
          time: '12:30',
        ),
      );
      await tester.pumpWidget(MaterialApp(home: Center(child: label)));
      final title = tester.widget<Text>(find.text(label.data.name));
      expect(title.style!.fontSize, preset == 'small' ? 24 : 28);
      expect(title.maxLines, 2);
      expect(title.overflow, TextOverflow.ellipsis);
      expect(label.warnings.any((warning) => warning.contains('商品名')), isTrue);
      expect(tester.takeException(), isNull);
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
