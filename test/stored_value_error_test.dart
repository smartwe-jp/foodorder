import 'package:flutter_test/flutter_test.dart';
import 'package:foodorder/app/modules/settlement/stored_value_error.dart';

void main() {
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
