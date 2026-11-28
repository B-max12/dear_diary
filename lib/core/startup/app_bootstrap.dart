import '../config/env.dart';

enum AppStartupState { ready, readyOffline }

abstract final class AppBootstrap {
  static Future<AppStartupState> initialize() async {
    await Env.ensureLoaded();
    return AppStartupState.readyOffline;
  }
}
