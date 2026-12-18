import 'dart:async';

class ScanLoading {
  ScanLoading(
      {required this.show, required this.dismiss, required this.onTimeout});

  final void Function() show;
  final Future<void> Function() dismiss;
  final void Function() onTimeout;
  Timer? _timer;

  void onInput(String value) {
    if (value.trim().isEmpty) {
      stop();
      return;
    }
    if (_timer != null) return;
    show();
    _timer = Timer(const Duration(seconds: 60), () {
      stop();
      onTimeout();
    });
  }

  Future<void> stop() async {
    if (_timer == null) return;
    _timer?.cancel();
    _timer = null;
    await dismiss();
  }
}
