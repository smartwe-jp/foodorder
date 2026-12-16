import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:logging/logging.dart';
import 'package:foodorder/app/services/app_log_models.dart';
import 'package:foodorder/app/services/payment_event_codes.dart';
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

  for (final success in [true, false]) {
    test('wallet refund emits one terminal event, success=$success', () async {
      final controller = RecordingRefundController();
      addTearDown(controller.orderIdController.dispose);
      controller.refundInfo.assignAll({
        'payChannel': 'StoredValue',
        'orderId': '123',
        'amount': 1200,
      });
      final events = <AppLogMessage>[];
      final subscription = Logger('RefundFlow').onRecord.listen((record) {
        final event = AppLogMessage.tryDecode(record.message);
        if (event != null && event.upload) events.add(event);
      });
      addTearDown(subscription.cancel);
      var calls = 0;
      final result = controller.monitorWalletRefund(() async {
        calls++;
        if (!success) throw StateError('unconfirmed');
      });
      if (success) {
        await result;
      } else {
        await expectLater(result, throwsStateError);
      }
      expect(calls, 1);
      expect(events.map((e) => e.eventCode), [
        PaymentEventCode.refundFlowStarted,
        PaymentEventCode.refundExecuteStarted,
        success
            ? PaymentEventCode.refundExecuteSucceeded
            : PaymentEventCode.refundExecuteFailed,
        success
            ? PaymentEventCode.refundFlowSucceeded
            : PaymentEventCode.refundFlowFailed,
      ]);
      expect(events.map((e) => e.flowId).toSet(), hasLength(1));
      expect(events.last.data['refund_method'], 'stored_value');
    });
  }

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
