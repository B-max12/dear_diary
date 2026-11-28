import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:flutter/services.dart';

import '../../domain/entities/app_customizations.dart';

/// Switches the Android launcher icon at runtime using activity aliases
/// (StoryPad-compatible `PackageManager.setComponentEnabledSetting`).
class AppLogoService {
  AppLogoService._();
  static final AppLogoService instance = AppLogoService._();

  static const MethodChannel _channel =
      MethodChannel('com.yourname.deardiary/app_logo');

  String? _aliasFor(AppIconStyle style) => switch (style) {
        AppIconStyle.classic => null,
        AppIconStyle.botanical => 'com.yourname.deardiary.MainActivityBotanical',
        AppIconStyle.midnight => 'com.yourname.deardiary.MainActivityMidnight',
        AppIconStyle.golden => 'com.yourname.deardiary.MainActivityGolden',
        AppIconStyle.custom01 => 'com.yourname.deardiary.MainActivityCustom01',
        AppIconStyle.custom02 => 'com.yourname.deardiary.MainActivityCustom02',
        AppIconStyle.custom03 => 'com.yourname.deardiary.MainActivityCustom03',
        AppIconStyle.custom04 => 'com.yourname.deardiary.MainActivityCustom04',
        AppIconStyle.custom05 => 'com.yourname.deardiary.MainActivityCustom05',
        AppIconStyle.custom06 => 'com.yourname.deardiary.MainActivityCustom06',
        AppIconStyle.custom07 => 'com.yourname.deardiary.MainActivityCustom07',
        AppIconStyle.custom08 => 'com.yourname.deardiary.MainActivityCustom08',
        AppIconStyle.custom09 => 'com.yourname.deardiary.MainActivityCustom09',
        AppIconStyle.custom10 => 'com.yourname.deardiary.MainActivityCustom10',
        AppIconStyle.custom11 => 'com.yourname.deardiary.MainActivityCustom11',
        AppIconStyle.custom12 => 'com.yourname.deardiary.MainActivityCustom12',
        AppIconStyle.custom13 => 'com.yourname.deardiary.MainActivityCustom13',
        AppIconStyle.custom14 => 'com.yourname.deardiary.MainActivityCustom14',
        AppIconStyle.custom15 => 'com.yourname.deardiary.MainActivityCustom15',
      };

  Future<bool> setAppIcon(AppIconStyle style) async {
    if (kIsWeb || !Platform.isAndroid) return false;
    try {
      await _channel.invokeMethod<void>('setAppIcon', {
        'aliasName': _aliasFor(style),
      });
      return true;
    } catch (e) {
      debugPrint('[AppLogoService] setAppIcon failed: $e');
      return false;
    }
  }
}
