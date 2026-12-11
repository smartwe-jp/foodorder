import "package:flutter/material.dart";
import "package:flutter_screenutil/flutter_screenutil.dart";
import "package:flutter_test/flutter_test.dart";
import "package:foodorder/app/modules/menuPage/views/option_widgets/option_view.dart";

void main() {
  test("mixed option IDs stay consistent from default selection to rendering",
      () {
    const groupId = 437589135628107776;
    const optionId = 437589138677628928;
    final prepared = OptionView.prepareState(itemPrice: 100, optionInfo: const [
      {
        "groupCode": groupId,
        "groupName": "甘さ",
        "optionVoList": [
          {
            "optionCode": optionId,
            "group": groupId,
            "checked": true,
            "mainTitle": "あり",
            "currentPrice": 10
          },
          {"optionCode": "002", "group": "437589135628107776"},
        ],
      },
    ]);
    final group = prepared.optionGroupList.single;
    final options = prepared.optionInfo.single["optionVoList"] as List;
    expect(group.groupCode, "437589135628107776");
    expect(options.first["group"], group.groupCode);
    expect(options.first["optionCode"], "437589138677628928");
    expect(prepared.selectOptionCodes, [options.first["optionCode"]]);
    expect(options.last["optionCode"], "002");
    expect(prepared.currentPrice, 110);
  });

  testWidgets('replacing a default in each group preserves earlier selections',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final groups = [
      for (var group = 1; group <= 3; group++)
        {
          'groupCode': group,
          'groupName': 'Group $group',
          'multipleState': 1,
          'optionVoList': [
            for (var choice = 0; choice <= 1; choice++)
              {
                'optionCode': '$group-$choice',
                'mainTitle': 'Choice $group-$choice',
                'checked': choice == 0,
                'currentPrice': choice,
              },
          ],
        },
    ];
    List? cartCodes;
    int? cartPrice;
    await tester.pumpWidget(MaterialApp(
      home: Builder(builder: (context) {
        ScreenUtil.init(context, designSize: const Size(1080, 1920));
        return Scaffold(
            body: OptionView(
          languageKey: 'en',
          isLabel: true,
          itemPrice: 100,
          originalPrice: 100,
          mainTitle: 'Meal',
          subtitle: [],
          optionInfo: groups,
          addToCartCallback: (price, codes, title) {
            cartCodes = List.of(codes);
            cartPrice = price;
          },
        ));
      }),
    ));
    for (var group = 1; group <= 3; group++) {
      await tester.tap(find.text('Choice $group-1'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    await tester.tap(find.text('add_option_cart'));
    await tester.pumpAndSettle();
    expect(cartCodes, ['1-1', '2-1', '3-1']);
    expect(cartPrice, 103);
  });
}
