import 'dart:math' as math;

import 'package:barcode_widget/barcode_widget.dart';
import 'package:flutter/material.dart';
import 'package:print_image_generate_tool/print_image_generate_tool.dart';

/// Dimensions are print pixels, independent of the terminal's screen scale.
class LabelPrintSettings {
  final int width;
  final int height;
  final String preset;
  final bool rotate;
  static const double extraTopInset = 4;
  static const double legacyQrScale = .8;
  static const double qrBottomInset = 36;
  final bool qrOnRight;
  final bool printQr;

  const LabelPrintSettings(
      {required this.width,
      required this.height,
      this.preset = 'legacy',
      this.rotate = false,
      this.qrOnRight = false,
      this.printQr = true});

  factory LabelPrintSettings.fromPrinter(Map printer) {
    final parts = '${printer['labelSize'] ?? '300x225'}'.split('x');
    final width = parts.length == 2 ? int.tryParse(parts[0]) : null;
    final height = parts.length == 2 ? int.tryParse(parts[1]) : null;
    final preset = printer['labelFontPreset'];
    return LabelPrintSettings(
      width: width != null && width > 0 ? width : 300,
      height: height != null && height > 0 ? height : 225,
      // Migrate the previous large preset to the current standard size.
      preset: preset == 'small'
          ? 'small'
          : (preset == 'standard' || preset == 'large' ? 'standard' : 'legacy'),
      rotate: printer['direction'] == 1,
      qrOnRight: printer['labelQrSide'] == 'right',
      printQr: printer['printOptionCode'] ?? true,
    );
  }

  bool get isLegacy => preset == 'legacy';
  bool get isNarrow => width <= 300 && height >= 375;
  double get fontScale => preset == 'small' ? 0.8 : 1;
  double get nameSize => 32 * fontScale;
  double get optionSize => 28 * fontScale;
  double get metadataSize => 18 * fontScale;
  bool get supportsQr => width >= 225 && height >= 225;
}

enum OrderType {
  shopin(Icons.home_outlined),
  takeout(Icons.shopping_bag_outlined),
  pickup(Icons.shopping_bag_outlined),
  delivery(Icons.delivery_dining_sharp);

  const OrderType(this.icon);
  final IconData icon;
}

/// Adds an optional leading column beside the complete original header.
class ProductLabelHeader extends StatelessWidget {
  static const double symbolSize = 48;
  static const double gap = 3;
  final OrderType type;
  final Widget content;
  const ProductLabelHeader(this.type, this.content, {super.key});

  @override
  Widget build(BuildContext context) {
    if (type == OrderType.shopin) return content;
    return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      Icon(type.icon, size: symbolSize, color: Colors.black),
      const SizedBox(width: gap),
      Expanded(child: content),
    ]);
  }
}

class ProductLabelData {
  final OrderType orderType;
  final String name, number, options, index, time, orderId, shopName, qr;
  const ProductLabelData(
      {required this.name,
      required this.number,
      required this.options,
      required this.index,
      required this.time,
      this.orderId = '',
      this.shopName = '',
      this.orderType = OrderType.shopin,
      this.qr = ''});

  static const sample = ProductLabelData(
      orderType: OrderType.takeout,
      name: '特製チーズハンバーグ弁当,特製チーズハンバーグ弁当',
      number: '12345',
      index: '12-3',
      options: 'ご飯: 大盛り、ソース: 別添え、追加: チーズ x 2、温泉卵、辛さ: 辛口',
      time: '10-08 12:30',
      orderId: 'TEST-12345',
      shopName: 'テスト店舗',
      qr: 'https://example.com/label-test');
}

class _LabelText {
  final String value;
  final double size;
  final int lines;
  final bool clipped;
  final bool bold;
  const _LabelText(this.value, this.size, this.lines, this.clipped, this.bold);

  TextStyle get style => TextStyle(
      fontFamily: 'NotoSansJP',
      fontSize: size,
      height: 1.15,
      color: Colors.black,
      fontWeight: bold ? FontWeight.bold : FontWeight.normal);

  Widget get widget => Text(value,
      style: style,
      maxLines: lines,
      textScaler: TextScaler.noScaling,
      overflow: TextOverflow.ellipsis);
}

class ProductLabel extends StatelessWidget with ATempWidget {
  final LabelPrintSettings settings;
  final ProductLabelData data;
  const ProductLabel({super.key, required this.settings, required this.data});

  @override
  int get pixelPagerWidth => settings.width;
  @override
  int get pixelPagerHeight => settings.height;
  @override
  double get pixelRatio => 1;

  _LabelText _fit(String value, double width, double height, double preferred,
      double minimum, int maxLines,
      {bool bold = false}) {
    final lines =
        math.max(1, math.min(maxLines, (height / (preferred * 1.15)).floor()));
    var size = preferred;
    bool clipped;
    do {
      final text = _LabelText(value, size, lines, false, bold);
      final painter = TextPainter(
          text: TextSpan(text: value, style: text.style),
          textDirection: TextDirection.ltr,
          maxLines: lines)
        ..layout(maxWidth: width);
      clipped = painter.didExceedMaxLines || painter.height > height;
      painter.dispose();
      if (!clipped || size <= minimum) break;
      size = math.max(minimum, size - 1);
    } while (true);
    return _LabelText(value, size, lines, clipped, bold);
  }

  // Fixed budgets keep long titles or metadata from pushing options off paper.
  double get _contentWidth => settings.width - 12.0;
  bool get _showQr =>
      settings.printQr && settings.supportsQr && data.qr.isNotEmpty;
  // Smaller labels reserve a smaller QR region instead of hiding the code.
  double get _qrSize =>
      math.min(140, math.min(settings.width * .32, settings.height * .32));
  double get _qrTextWidth => _contentWidth - _qrSize - 6;
  int get _qrMetadataLines => _qrSize >= 110 ? 2 : 1;
  double get _footerHeight =>
      _showQr ? _qrSize + 4 : (data.orderId.isEmpty ? 24 : 46);
  double get _nameHeight =>
      settings.nameSize * 1.15 * (settings.isNarrow ? 3 : 2);
  double get _numberHeight => settings.isNarrow ? settings.nameSize * 1.15 : 0;
  double get _optionHeight => math.max(0,
      settings.height - LabelPrintSettings.extraTopInset - (_showQr ? LabelPrintSettings.qrBottomInset + 1 + (settings.isNarrow ? 18 : 0) : 12) - _nameHeight - _numberHeight - 5 - _footerHeight);
  double get _headerWidth => _contentWidth - (data.orderType == OrderType.shopin
      ? 0 : ProductLabelHeader.symbolSize + ProductLabelHeader.gap);
  _LabelText get _name => _fit(
      data.name,
      settings.isNarrow ? _headerWidth : _headerWidth * .68,
      _nameHeight,
      settings.nameSize,
      settings.nameSize - 4 * settings.fontScale,
      settings.isNarrow ? 3 : 2,
      bold: true);
  _LabelText get _options => _fit(data.options, _contentWidth, _optionHeight,
      settings.optionSize, settings.optionSize - 2 * settings.fontScale, 100);

  List<String> get warnings => [
        if (_name.clipped) '商品名が省略されています。',
        if (data.options.isNotEmpty &&
            (_optionHeight < settings.optionSize * 1.15 || _options.clipped))
          'オプションが省略されています。小さい文字または大きいラベルを選択してください。',
        if (settings.printQr && data.qr.isNotEmpty && !settings.supportsQr)
          'このサイズはQRコードに対応していません。',
      ];

  @override
  Widget build(BuildContext context) {
    final numberWidth =
        settings.isNarrow ? _headerWidth * .65 : _headerWidth * .32;
    final number = _fit(
        '# ${data.number}',
        numberWidth,
        settings.nameSize * 1.15,
        settings.nameSize,
        settings.nameSize - 4 * settings.fontScale,
        1,
        bold: true);
    final numbered = FittedBox(fit: BoxFit.scaleDown, child: number.widget);
    final index = _fit(
        data.index,
        settings.isNarrow ? _headerWidth * .35 : numberWidth,
        settings.nameSize * 1.15,
        settings.nameSize,
        settings.nameSize - 4 * settings.fontScale,
        1,
        bold: true);
    final header = settings.isNarrow
        ? Column(mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
                height: _numberHeight,
                child: Row(children: [
                Expanded(
                      flex: 65,
                      child: Align(
                          alignment: Alignment.centerRight,
                          child: numbered)),
                  Expanded(
                      flex: 35,
                      child: Align(
                          alignment: Alignment.centerRight,
                          child: index.widget))

                ])),
              _name.widget
          ])
        : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(flex: 68, child: _name.widget),
              Expanded(
                  flex: 32,
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Align(
                            alignment: Alignment.centerRight,
                            child: numbered),
                        Align(
                            alignment: Alignment.centerRight,
                            child: index.widget),
                      ]))

            ]);
    return SizedBox(
        width: settings.width.toDouble(),
        height: settings.height.toDouble(),
        child: Directionality(
            textDirection: TextDirection.ltr,
            child: ClipRect(
                child: ColoredBox(
                    color: Colors.white,
                    child: Transform.rotate(
                        angle: settings.rotate ? math.pi : 0,
                        child: Padding(
                            padding: EdgeInsets.only(left:6, right: 6, top: 1 + LabelPrintSettings.extraTopInset, bottom: _showQr ? LabelPrintSettings.qrBottomInset : (settings.isNarrow ? 20 : 10)),
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (settings.isNarrow) const SizedBox(height:18),
                                  ProductLabelHeader(data.orderType, header),
                                  const Divider(height: 2, thickness: 2, color: Colors.black),
                                  const SizedBox(height: 3),
                                  Expanded(
                                      child: SizedBox(
                                          width: double.infinity,
                                          child: _optionHeight >=
                                                  settings.optionSize * 1.15
                                              ? _options.widget
                                              : const SizedBox.shrink())),
                                  SizedBox(
                                      height: _footerHeight,
                                      child: Row(
                                        textDirection: settings.qrOnRight ? TextDirection.rtl : TextDirection.ltr,
                                        crossAxisAlignment: CrossAxisAlignment.end,
                                        children: [
                                        if (_showQr) ...[
                                          BarcodeWidget(
                                              width: _qrSize,
                                              height: _qrSize,
                                              barcode: Barcode.qrCode(),
                                              data: data.qr),
                                          const SizedBox(width: 6)
                                        ],
                                        Expanded(
                                            child: Column(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.end,
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.end,
                                                children: [
                                              if (_showQr) ...[
                                                _fit(
                                                        data.shopName,
                                                        _qrTextWidth,
                                                        settings.metadataSize *
                                                            1.15 *
                                                            _qrMetadataLines,
                                                        settings.metadataSize,
                                                        settings.metadataSize,
                                                        _qrMetadataLines)
                                                    .widget,
                                                _fit(
                                                        data.orderId,
                                                        _qrTextWidth,
                                                        settings.metadataSize *
                                                            1.15 *
                                                            _qrMetadataLines,
                                                        settings.metadataSize,
                                                        settings.metadataSize,
                                                        _qrMetadataLines)
                                                    .widget
                                              ],
                                              if (!_showQr &&
                                                  data.orderId.isNotEmpty)
                                                _fit(
                                                        data.orderId,
                                                        _contentWidth,
                                                        22,
                                                        settings.metadataSize,
                                                        settings.metadataSize,
                                                        1)
                                                    .widget,
                                              _fit(
                                                      data.time,
                                                      _contentWidth -
                                                          (_showQr
                                                              ? _qrSize + 6
                                                              : 0),
                                                      24,
                                                      settings.metadataSize,
                                                      settings.metadataSize,
                                                      1)
                                                  .widget,
                                            ])),
                                      ])),
                                ])))))));
  }
}
