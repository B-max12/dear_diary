package com.yourname.deardiary

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
  override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)
    val messenger = flutterEngine.dartExecutor.binaryMessenger
    MethodChannel(
      messenger,
      "com.yourname.deardiary/app_logo"
    ).setMethodCallHandler { call, result ->
      if (call.method == "setAppIcon") {
        val aliasName = call.argument<String?>("aliasName")
        AppLogoService.set(this, aliasName, result)
      } else {
        result.notImplemented()
      }
    }
    WebsiteUpdaterPlugin.register(this, messenger)
  }
}
