import 'dart:async';

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodorder/app/config/http_conf.dart';
import 'package:foodorder/app/services/wallet_refund_service.dart';

WalletRefundService isolatedService(
        {required Future<dynamic> Function(String) send}) =>
    WalletRefundService(
        send: send,
        wasSubmitted: (_) async => false,
        markSubmitted: (_) async {});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('blocks concurrent requests across instances before storage completes',
      () async {
    final stored = Completer<void>();
    var calls = 0;
    final first = WalletRefundService(
      wasSubmitted: (_) async => false,
      markSubmitted: (_) => stored.future,
      send: (_) async {
        calls++;
        return {'code': 200, 'data': true};
      },
    );
    final pending = first.refund('001');
    await expectLater(WalletRefundService().refund('1'),
        throwsA(isA<WalletRefundException>()));
    expect(calls, 0);
    stored.complete();
    await pending;
    expect(calls, 1);
  });

  test(
      'persisted marker blocks repeats after success, timeout and server error',
      () async {
    for (final outcome in ['success', 'timeout', 'databaseError']) {
      SharedPreferences.setMockInitialValues({});
      var calls = 0;
      final service = WalletRefundService(send: (_) async {
        calls++;
        // The durable marker must already exist before the request is sent.
        final prefs = await SharedPreferences.getInstance();
        expect(
            prefs
                .getKeys()
                .any((key) => key.startsWith('wallet_refund_submitted:')),
            isTrue);
        if (outcome == 'timeout') throw TimeoutException('timeout');
        if (outcome == 'databaseError') {
          return {'code': 'BAD_REQUEST', 'message': '返金後、注文情報の更新は失敗しました。、'};
        }
        return {'code': 200, 'data': true};
      });
      if (outcome == 'success') {
        await service.refund('99');
      } else {
        await expectLater(service.refund('99'), throwsA(isA<Exception>()));
      }
      // New service models returning to the page / reloading persisted state.
      final recreated = WalletRefundService(send: (_) async {
        calls++;
      });
      await expectLater(
          recreated.refund('99'), throwsA(isA<WalletRefundException>()));
      expect(calls, 1);
    }
  });

  test('does not send if durable recording fails', () async {
    var calls = 0;
    final service = WalletRefundService(
      wasSubmitted: (_) async => false,
      markSubmitted: (_) async => throw StateError('disk failure'),
      send: (_) async {
        calls++;
      },
    );
    await expectLater(service.refund('1'), throwsStateError);
    expect(calls, 0);
  });

  test('preserves the full order ID and uses the documented wallet path',
      () async {
    String? requestedUrl;
    final service = isolatedService(send: (url) async {
      requestedUrl = url;
      return Response(
        requestOptions: RequestOptions(path: url),
        data: {'code': 200, 'data': true},
      );
    });
    await service.refund('470590770867798016');
    expect(requestedUrl, '${base_url}web/boot/walletRefund/470590770867798016');
  });

  test('requires both application success and boolean true', () async {
    for (final body in [
      {'code': 200, 'data': false},
      {'code': 200, 'data': 'true'},
      {'code': 400, 'data': true},
      {
        'code': 200,
        'data': {'result': true}
      },
      '<html>error</html>',
      null,
    ]) {
      await expectLater(
        isolatedService(send: (_) async => body).refund('1'),
        throwsA(isA<WalletRefundException>()),
      );
    }
    await isolatedService(
      send: (_) async => '{"code":200,"data":true}',
    ).refund('0');
  });

  test('rejects invalid or out-of-range IDs before sending', () async {
    var calls = 0;
    final service = isolatedService(send: (_) async {
      calls++;
    });
    for (final id in [null, '', '-1', '1.0', '1/2', '9223372036854775808']) {
      await expectLater(
          service.refund(id), throwsA(isA<WalletRefundException>()));
    }
    expect(calls, 0);
  });

  test('retains documented HTTP error message without retrying', () async {
    for (final status in [400, 500]) {
      var calls = 0;
      final service = isolatedService(send: (url) async {
        calls++;
        final options = RequestOptions(path: url);
        throw DioException(
          requestOptions: options,
          response: Response(
            requestOptions: options,
            statusCode: status,
            data: {'code': 'BAD_REQUEST', 'message': '返金後、注文情報の更新は失敗しました。、'},
          ),
        );
      });
      await expectLater(
          service.refund('1'),
          throwsA(
            isA<WalletRefundException>()
                .having((e) => e.message, 'message', '返金後、注文情報の更新は失敗しました。、'),
          ));
      expect(calls, 1);
    }
  });

  test('does not retry an uncertain timeout result', () async {
    var calls = 0;
    final service = isolatedService(send: (_) async {
      calls++;
      throw TimeoutException('timeout');
    });
    await expectLater(service.refund('1'), throwsA(isA<TimeoutException>()));
    expect(calls, 1);
  });
}
