import 'package:flutter_test/flutter_test.dart';
import 'package:foodorder/app/printing/receipt_payment.dart';

void main() {
  Map<String, dynamic> receipt() => {
    'payMethod': '現金支払',
    'memberNo': null,
    'change': null,
    'payPrice': 350,
    'printInfo': {'pay_type': 'Paid', 'payment_code': ''},
  };

  test('confirmed stored value overrides cash before saving and printing', () {
    final data = receipt();
    applyReceiptPayment(data, storedValuePaid: true);
    expect(data, {...receipt(), 'payMethod': '会員カード'});
  });

  test('explicit stored value channel on receipt overrides cash', () {
    final data = receipt()..['payChannel'] = 'StoredValue';
    applyReceiptPayment(data, storedValuePaid: false);
    expect(data['payMethod'], '会員カード');
  });

  test('paid status, null change and membership do not imply stored value', () {
    for (final method in ['現金支払', 'Edy', 'クレジットカード']) {
      final data = receipt()..['payMethod'] = method;
      applyReceiptPayment(data, storedValuePaid: false);
      expect(data['payMethod'], method);
      data['memberNo'] = '123';
      applyReceiptPayment(data, storedValuePaid: false);
      expect(data['payMethod'], method);
    }
  });
}
