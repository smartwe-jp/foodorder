import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:foodorder/app/controllers/app_config.dart';
import 'package:foodorder/app/controllers/machine_info.dart';
import 'package:foodorder/app/modules/reimburseOrder/controllers/reimburse_order_controller.dart';

// Exercise the real dispatcher without contacting a payment terminal or API.
class RecordingRefundController extends ReimburseOrderController {
  final List<String> calls = [];
  dynamic cashAmount;

  @override
  showPosEasyLoading() => calls.add('loading');
  @override
  startOutPutMoney(amount) async {
    cashAmount = amount;
    calls.add('cash');
  }

  @override
  refundCreditCard() => calls.add('credit');
  @override
  refundScanCodePay() => calls.add('scan');
  @override
  Future<void> refundWalletPay() async => calls.add('wallet');
  @override
  refundFailedAlert() => calls.add('unsupported');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    Get.testMode = true;
    Get.put(AppConfig());
    Get.put(MachineInfoController());
  });
  tearDown(() => Get.reset());

  for (final entry in {
    'Cash': ['loading', 'cash'],
    'CreditCard': ['loading', 'credit'],
    'StoredValue': ['wallet'],
    'Wechat': ['loading', 'scan'],
    'Edy': ['unsupported'],
  }.entries) {
    test('${entry.key} retains its independent refund route', () async {
      final controller = RecordingRefundController();
      controller.refundInfo.assignAll({
        'payChannel': entry.key,
        'orderId': '470590770867798016',
        'amount': 1200,
      });
      await controller.refoundOrder();
      expect(controller.calls, entry.value);
      if (entry.key == 'Cash') expect(controller.cashAmount, 1200);
      controller.orderIdController.dispose();
    });
  }
}
