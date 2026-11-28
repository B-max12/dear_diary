import 'package:dear_diary/presentation/providers/session_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('fresh installs keep their local owner across launches', () async {
    SharedPreferences.setMockInitialValues({});
    final first = await LocalProfileStore().load();
    expect((await LocalProfileStore().load()).id, first.id);
  });
  test('upgrade keeps the active diary owner without cloud access', () async {
    const id = 'f265853e-de02-4131-9cf6-584aad2fadc4';
    SharedPreferences.setMockInitialValues({'sb-test-auth-token': '{"user":{"id":"$id"}}'});
    expect((await LocalProfileStore().load()).id, id);
  });
}
