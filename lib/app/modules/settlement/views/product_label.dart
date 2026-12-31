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
  static const double titleBaseSize = 32;
  static const double titleMinSize = 28;
  static const int titleMaxLines = 2;
  static const double titleLineHeight = 1.15;
  static final double stackedTitleHeight =
      (titleBaseSize * titleLineHeight).ceilToDouble() * titleMaxLines;
  static const double smallTitleSize = 24;
  double get nameSize => preset == 'small' ? smallTitleSize : titleBaseSize;
  double get minNameSize => preset == 'small' ? smallTitleSize : titleMinSize;
  double get numberSize => 32 * fontScale;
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
class ThreeColumnLabelHeader extends StatelessWidget {
  static const double symbolSize = 48;
  static const double gap = 3;
  final OrderType type;
  final Widget content;
  const ThreeColumnLabelHeader(this.type, this.content, {super.key});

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

class ProductLabelHeader extends StatelessWidget {
  final OrderType type;
  final String number;
  final String index;
  final double numberSize;
  final double? indexSize;
  final Widget title;
  final double? titleHeight;

  const ProductLabelHeader({
    super.key,
    required this.type,
    required this.number,
    required this.index,
    required this.numberSize,
    this.indexSize,
    required this.title,
    this.titleHeight,
  });

  static double rowHeight(double size) => (size * 1.15).ceilToDouble();

  Widget _identifier(String value, double size, Alignment alignment) =>
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: alignment,
        child: Text(value,
            maxLines: 1,
            textScaler: TextScaler.noScaling,
            style: TextStyle(
                fontFamily: 'NotoSansJP',
                fontSize: size,
                height: 1.15,
                color: Colors.black,
                fontWeight: FontWeight.bold)),
      );

  @override
  Widget build(BuildContext context) {
    final height = rowHeight(numberSize);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: height,
          child: Row(children: [
            if (type != OrderType.shopin) ...[
              Icon(type.icon, size: height, color: Colors.black),
              const SizedBox(width: 3),
            ],
            Expanded(
              flex: 65,
              child: _identifier('# $number', numberSize, Alignment.centerLeft),
            ),
            const SizedBox(width: 4),
            Expanded(
              flex: 35,
              child: _identifier(index, indexSize ?? numberSize, Alignment.centerRight),
            ),
          ]),
        ),
        if (titleHeight == null)
          title
        else
          SizedBox(
            height: titleHeight,
            child: Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(width: double.infinity, child: title),
            ),
          ),
      ],
    );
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
  final double height;
  const _LabelText(this.value, this.size, this.lines, this.clipped, this.bold,
      {this.height = 0});

  TextStyle get style => TextStyle(
      fontFamily: 'NotoSansJP',
      fontSize: size,
      height: LabelPrintSettings.titleLineHeight,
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
      {bool bold = false, bool fitAllLines = false}) {
    final lines = fitAllLines
        ? maxLines
        : math.max(1, math.min(maxLines, (height / (preferred * 1.15)).floor()));
    var size = preferred;
    bool clipped;
    double measuredHeight;
    do {
      final text = _LabelText(value, size, lines, false, bold);
      final painter = TextPainter(
          text: TextSpan(text: value, style: text.style),
          textDirection: TextDirection.ltr,
          maxLines: lines)
        ..layout(maxWidth: width);
      measuredHeight = painter.height;
      clipped = painter.didExceedMaxLines || measuredHeight > height;
      painter.dispose();
      if (!clipped || size <= minimum) break;
      size = math.max(minimum, size - 1);
    } while (true);
    return _LabelText(value, size, lines, clipped, bold, height: measuredHeight);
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
      _showQr ? _qrSize : (data.orderId.isEmpty ? 24 : 46);
  double get _numberHeight => ProductLabelHeader.rowHeight(settings.numberSize);
  double get _bodyHeight => math.max(
      0,
      settings.height -
          (1 + LabelPrintSettings.extraTopInset) -
          (settings.isNarrow ? 18 : 0) -
          (_showQr ? LabelPrintSettings.qrBottomInset : (settings.isNarrow ? 20 : 10)) -
          _numberHeight -
          5 -
          _footerHeight);
  double? get _titleHeight => settings.preset == 'small'
      ? null
      : math.min(_bodyHeight, LabelPrintSettings.stackedTitleHeight);

  // Short labels have room for options alongside the QR, below the divider.
  bool get _compactFooter => _showQr && _titleHeight != null &&
      _bodyHeight - _titleHeight! < settings.optionSize * 1.15 &&
      data.options.isNotEmpty;

  _LabelText get _name => _fit(
      data.name,
      _contentWidth,
      _titleHeight ?? _bodyHeight,
      settings.nameSize,
      settings.minNameSize,
      LabelPrintSettings.titleMaxLines,
      fitAllLines: true,
      bold: true);
  _LabelText? _options(_LabelText name) {
    if (_compactFooter) {
      return _fit(data.options, _qrTextWidth, 32, settings.optionSize, 26, 1);
    }
    final height = _bodyHeight - (_titleHeight ?? name.height);
    final minimum = settings.optionSize - 2 * settings.fontScale;
    if (data.options.isEmpty || height < minimum * 1.15) return null;
    return _fit(data.options, _contentWidth, height, settings.optionSize,
        minimum, 100);
  }

  Widget _compactQrDetails(_LabelText name) {
    final details = [data.orderId, data.time].where((s) => s.isNotEmpty).join('  ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _options(name)!.widget,
        for (final text in [data.shopName, details])
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: _LabelText(text, settings.metadataSize, 1, false, false).widget,
            ),
          ),
      ],
    );
  }

  List<String> get warnings {
    final name = _name;
    final options = _options(name);
    return [
      if (name.clipped) '商品名が省略されています。',
      if (data.options.isNotEmpty && (options == null || options.clipped))
        'オプションが省略されています。小さい文字または大きいラベルを選択してください。',
      if (settings.printQr && data.qr.isNotEmpty && !settings.supportsQr)
        'このサイズはQRコードに対応していません。',
    ];
  }

  @override
  Widget build(BuildContext context) {
    final name = _name;
    final header = ProductLabelHeader(
      type: data.orderType,
      number: data.number,
      index: data.index,
      numberSize: settings.numberSize,
      title: name.widget,
      titleHeight: _titleHeight,
    );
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
                                  header,
                                  const Divider(height: 2, thickness: 2, color: Colors.black),
                                  const SizedBox(height: 3),
                                  Expanded(
                                      child: SizedBox(
                                          width: double.infinity,
                                          child: _compactFooter ? null : _options(name)?.widget)),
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
                                            child: _compactFooter
                                                ? _compactQrDetails(name)
                                                : Column(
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
