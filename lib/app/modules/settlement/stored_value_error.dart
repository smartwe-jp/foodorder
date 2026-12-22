import 'dart:convert';

// The wallet service sometimes embeds the JSON body and HTTP headers in message.
final _walletFailure = RegExp(
  r'wallet settlement service failed\s*:|<\d{3}\s+[^,]*,\s*\{',
  caseSensitive: false,
);
final _innerMessage = RegExp(r'"message"\s*:\s*("(?:[^"\\]|\\.)*")');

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
    var message = value.trim();
    if (_walletFailure.hasMatch(message)) {
      final match = _innerMessage.firstMatch(message);
      if (match == null) continue;
      try {
        message = (jsonDecode(match.group(1)!) as String).trim();
      } on FormatException {
        continue;
      }
    }
    if (message.isNotEmpty && !_stackTrace.hasMatch(message)) return message;
  }
  return '';
}
