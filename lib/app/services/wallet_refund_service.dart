import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/http_conf.dart';
import 'HttpService.dart';

class WalletRefundException implements Exception {
  const WalletRefundException(this.message);
  final String message;
}

/// The endpoint performs a refund, despite using GET. Never retry automatically.
class WalletRefundService {
  WalletRefundService({
    Future<dynamic> Function(String url)? send,
    Future<bool> Function(String key)? wasSubmitted,
    Future<void> Function(String key)? markSubmitted,
  })  : _send = send ?? _get,
        _wasSubmitted = wasSubmitted ?? _readSubmission,
        _markSubmitted = markSubmitted ?? _writeSubmission;

  final Future<bool> Function(String key) _wasSubmitted;
  final Future<void> Function(String key) _markSubmitted;
  static final Set<String> _inFlight = {};

  static Future<bool> _readSubmission(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    return prefs.containsKey(key);
  }

  static Future<void> _writeSubmission(String key) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setBool(key, true)) {
      throw const WalletRefundException('返金記録を保存できないため、返金を開始しませんでした。');
    }
  }

  final Future<dynamic> Function(String url) _send;

  static Future<dynamic> _get(String url) =>
      request(url, method: 'GET', timeout: const Duration(seconds: 180));

  Future<void> refund(dynamic orderId) async {
    final id = orderId?.toString() ?? '';
    final number = BigInt.tryParse(id);
    if (!RegExp(r'^\d+$').hasMatch(id) ||
        number == null ||
        number > BigInt.parse('9223372036854775807')) {
      throw const WalletRefundException('注文番号が正しくありません。');
    }

    // Canonicalize before locking: "001" and "1" identify the same order.
    final url = '${servicePath['webBootWalletRefund']}$number';
    final key = 'wallet_refund_submitted:$url';
    if (!_inFlight.add(key)) {
      throw const WalletRefundException('この注文の返金は処理中です。');
    }
    try {
      if (await _wasSubmitted(key)) {
        throw const WalletRefundException(
          'この注文は返金要求を送信済みです。重複返金を防ぐため再送信できません。返金状況を確認してください。',
        );
      }
      // Persist BEFORE dispatch. Keep the marker even after timeout, an error,
      // or app restart: the wallet may have refunded before the local DB failed.
      // Do not expire it or clear it based on the order still appearing paid.
      await _markSubmitted(key);
      dynamic response;
      try {
        response = _decode(await _send(url));
      } on DioException catch (error) {
        throw WalletRefundException(_message(error.response?.data));
      }
      if (response is! Map ||
          response['code'] != 200 ||
          response['data'] != true) {
        throw WalletRefundException(_message(response));
      }
    } finally {
      _inFlight.remove(key);
    }
  }

  static dynamic _decode(dynamic value) {
    if (value is Response) value = value.data;
    if (value is String) {
      try {
        return json.decode(value);
      } on FormatException {
        return null;
      }
    }
    return value;
  }

  static String _message(dynamic value) {
    final body = _decode(value);
    if (body is Map) {
      for (final key in ['message', 'msg']) {
        final message = body[key];
        if (message is String &&
            message.trim().isNotEmpty &&
            message != 'success') {
          return message;
        }
      }
    }
    return '返金結果を確認できませんでした。';
  }
}
