import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app/data/repositories/tools_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('destroying all codes says whether those of hidden apps go too', () async {
    const channel = MethodChannel('com.example.notification_keeper/tools');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final asked = <Object?>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      asked.add((call.method, (call.arguments as Map?)?['withHidden']));
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await const ToolsRepository().shredAllCodes(withHidden: true);
    await const ToolsRepository().shredAllCodes(withHidden: false);
    expect(asked, [('shredAllCodes', true), ('shredAllCodes', false)]);
  });
}
