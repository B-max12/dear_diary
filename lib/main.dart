
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app.dart';
import 'core/config/env.dart';
import 'services/security/app_lock_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Env.ensureLoaded();
  } catch (_) {}

  try {
    await AppLockService.init();
  } catch (_) {}

  runApp(const ProviderScope(child: DearDiaryApp()));
}
