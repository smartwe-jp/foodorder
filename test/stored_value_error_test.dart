import 'package:flutter_test/flutter_test.dart';
import 'package:foodorder/app/modules/settlement/stored_value_error.dart';

void main() {
  test('extracts wallet message even when the HTTP headers are truncated', () {
    expect(
        storedValueError({
          'code': 'BAD_REQUEST',
          'message':
              'the request to wallet settlement service failed:<200 OK OK,'
                  '{"code":4103,"message":"無効な決済コードです"},'
                  '[Date:"Fri,26 05:10:17 GMT", Server-Timing:"cfCacheStatus;',
          'msg': '请求失败',
        }),
        '無効な決済コードです');
  });

  test('decodes escaped quotes and Unicode for other wallet errors', () {
    expect(
        storedValueError({
          'message': r'<400 BAD_REQUEST,{"message" : "Card \"A\" \u7121効"},[]>',
        }),
        'Card "A" 無効');
  });

  test('never displays the HTTP wrapper if extraction fails', () {
    const prefix =
        'the request to wallet settlement service failed:<200 OK OK,';
    for (final body in [
      '{}',
      '{"message":"',
      r'{"message":"\q"}',
      '{"message":" "}'
    ]) {
      expect(storedValueError({'message': prefix + body}), '');
      expect(storedValueError({'message': prefix + body, 'msg': '请重试'}), '请重试');
    }
  });

  test('prefers the top-level payment message', () {
    expect(
        storedValueError({
          'message': ' 余额不足 ',
          'msg': '请求失败',
          'data': {'message': '支付失败', 'exceptionMessage': '内部错误'},
        }),
        '余额不足');
  });

  test('uses nested message, msg, then plain exception text', () {
    final data = {'message': '付款码已过期', 'exceptionMessage': '请重新扫码'};
    final response = {'message': ' ', 'msg': '支付失败', 'data': data};
    expect(storedValueError(response), '付款码已过期');
    data.remove('message');
    expect(storedValueError(response), '支付失败');
    response.remove('msg');
    expect(storedValueError(response), '请重新扫码');
  });

  test('skips exception dumps and falls back to the dialog default', () {
    const trace =
        'java.lang.RuntimeException: failed\n\tat pay.Card.run(Card.java:1)';
    expect(storedValueError({'message': trace, 'msg': '请重试'}), '请重试');
    expect(
        storedValueError({
          'data': {'exceptionMessage': trace}
        }),
        '');
    expect(storedValueError({'message': 500, 'data': null}), '');
    expect(storedValueError(null), '');
  });
}
