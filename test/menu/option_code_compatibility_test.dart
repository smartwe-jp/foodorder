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
}
