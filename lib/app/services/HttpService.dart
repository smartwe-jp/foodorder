import 'package:dio/dio.dart';
import 'package:flutter/rendering.dart';
import 'package:foodorder/app/services/CustomLogerHandler.dart';
import 'package:foodorder/app/services/showToast.dart';
import 'dart:async';

import '../config/index.dart';

Future request(
  String url, {
  method,
  parameters,
  link_parameters = "",
  Duration? timeout,
  CancelToken? cancelToken,
}) async {
  //parameters = parameters ?? {};
  method = method ?? 'GET';
  Timer? timeoutTimer;
  bool didTimeout = false;
  final effectiveCancelToken = cancelToken ?? CancelToken();

  try {
    Response? response;
    Dio dio = Dio();

    dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) {
        logI("Request: ${options.method} ${options.uri.path}");
        logI("Headers: ${options.headers}");
        logI("Data: ${options.data}");
        handler.next(options);
      },
      onResponse: (response, handler) {
        debugPrint("Response: ${response.statusCode} ${response.data}");
        handler.next(response);
      },
      onError: (DioException e, handler) {
        logE("Error: ${e.message}");
        logE(
          'HTTP error: ${e.requestOptions.method} ${e.requestOptions.uri.path} '
          'status=${e.response?.statusCode ?? "no response"} '
          'type=${e.type.name}',
        );
        if (e.response != null) {
          logE('HTTP error response body: ${e.response!.data}');
        }
        handler.next(e);
      },
    ));

    //By default, Dio serializes request data(except String type) to JSON. To send data in the application/x-www-form-urlencoded format instead, you can
    if (url == "smsCode" || url == "oauthToken") {
      dio.options.contentType = Headers.formUrlEncodedContentType;
    } else {
      dio.options.contentType = Headers.jsonContentType;
    }

    if (timeout != null) {
      timeoutTimer = Timer(timeout, () {
        didTimeout = true;
        if (!effectiveCancelToken.isCancelled) {
          effectiveCancelToken
              .cancel('Request timeout after ${timeout.inSeconds}s');
        }
      });
    }

    var request_url = servicePath[url] ?? url;
    if ((link_parameters?.isNotEmpty ?? true)) {
      request_url = "${request_url}${link_parameters}";
    }

    // Future.delayed(Duration(milliseconds: 1000)).then((e) {
    //   throw Exception('異常が生じてます。お近くのスタッフにお声かけください。...');
    // });

    // return;

    if (method == 'GET') {
      if (parameters != null) {
        response = await dio.get(request_url,
            queryParameters: parameters, cancelToken: effectiveCancelToken);
      } else {
        response = await dio.get(
          request_url,
          cancelToken: effectiveCancelToken,
        );
      }
    } else if (method == 'POST') {
      response = await dio.post(
        request_url,
        data: parameters,
        cancelToken: effectiveCancelToken,
      );
    } else if (method == 'DELETE') {
      response = await dio.delete(
        request_url,
        data: parameters,
        cancelToken: effectiveCancelToken,
      );
    } else if (method == 'PUT') {
      response = await dio.put(
        request_url,
        data: parameters,
        cancelToken: effectiveCancelToken,
      );
    }
    if (response?.statusCode == 200) {
      //var result = json.decode(response.toString());

      return response;
    } else {
      logE("HTTP request failed with status: ${response?.statusCode}");
      throw Exception('異常が生じてます。お近くのスタッフにお声かけください。...');
    }
  } catch (e) {

    if (e is DioException && didTimeout) {
      throw TimeoutException('Request timeout: $url', timeout);
    }
    logE("HTTP request error: $e");
    //if(newe.contains("502") || newe.contains("401") || newe.contains("403") || newe.contains("400") || newe.contains("404")){

    // showToast('異常が生じてます。お近くのスタッフにお声かけください〜。');
    // Future.delayed(Duration(milliseconds: 1000)).then((e) {
    //   Global.navigatorKey.currentState?.pushNamed("/transitPage");
    // });
    throw e;
  } finally {
    timeoutTimer?.cancel();
  }
}
