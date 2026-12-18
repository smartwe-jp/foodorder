final _stackTrace = RegExp(
  r'\b(?:[a-zA-Z_$][\w$]*\.)*[\w$]+(?:Exception|Error)\b|'
  r'\bat\s+[\w.$]+\(|#\d+\s+[\w.$]+|Caused by:|Traceback \(most recent call last\)',
);

/// An empty result lets the payment dialog use its localized failure message.
String storedValueError(dynamic response) {
  if (response is! Map) return '';
  final data = response['data'];
  for (final value in [
    response['message'],
    if (data is Map) data['message'],
    response['msg'],
    if (data is Map) data['exceptionMessage'],
  ]) {
    if (value is! String) continue;
    final message = value.trim();
    if (message.isNotEmpty && !_stackTrace.hasMatch(message)) return message;
  }
  return '';
}
