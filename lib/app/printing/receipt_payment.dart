/// Some stored-value receipts report the cash default even after payment.
void applyReceiptPayment(
  Map<String, dynamic> receipt, {
  required bool storedValuePaid,
}) {
  if (storedValuePaid || receipt['payChannel'] == 'StoredValue') {
    receipt['payMethod'] = '会員カード';
  }
}
