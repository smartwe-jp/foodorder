import 'package:flutter_test/flutter_test.dart';
import 'package:foodorder/app/modules/settlement/scan_loading.dart';

void main() {
  late ScanLoading loading;
  late List<String> events;

  setUp(() {
    events = [];
    loading = ScanLoading(
      show: () => events.add('show'),
      dismiss: () async => events.add('dismiss'),
      onTimeout: () => events.add('timeout'),
    );
  });

  testWidgets('starts immediately and expires 60s after first input',
      (tester) async {
    loading.onInput(' ');
    expect(events, isEmpty);
    loading.onInput('1');
    expect(events, ['show']);
    await tester.pump(const Duration(seconds: 59));
    loading.onInput('1234');
    expect(events, ['show']);
    await tester.pump(const Duration(seconds: 1));
    await loading.stop();
    expect(events, ['show', 'dismiss', 'timeout']);
  });

  testWidgets('a response cancels the old timeout before another scan',
      (tester) async {
    loading.onInput('123');
    await tester.pump(const Duration(seconds: 10));
    await loading.stop();
    expect(events, ['show', 'dismiss']);
    loading.onInput('456');
    await tester.pump(const Duration(seconds: 50));
    expect(events, ['show', 'dismiss', 'show']);
    loading.onInput('');
    await tester.pump(const Duration(seconds: 60));
    expect(events, ['show', 'dismiss', 'show', 'dismiss']);
  });
}
