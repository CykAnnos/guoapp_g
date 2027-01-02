import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'app_language.dart';
import 'core_bridge.dart';

class AppDevice {
  const AppDevice({
    this.television = false,
    this.version = '',
    this.usesCompatibleRendering = false,
  });
  final bool television;
  final String version;
  final bool usesCompatibleRendering;
  static const channel = MethodChannel('duanju/device');
  static final windowsDisableAnimations = ValueNotifier(false);
  static int _animationRevision = 0;

  /// True on legacy low-RAM / dual-core iOS devices (e.g. iPhone 6s 2+16GB
  /// with A9 GPU) or when iOS Low Power Mode is active.
  static bool legacyIosMode = false;

  /// True on iOS 15.x (e.g. iPhone 6s iOS 15.8.4) or legacy iOS hardware:
  /// disables all Liquid Glass / BackdropFilter GPU passes and renders a
  /// crisp, restrained native iOS 15 / Apple TV style UI at locked 60fps.
  static bool ios15NativeMode = false;

  /// Pure Google Material You (Material 3 / Google Docs style) on Android.
  static bool get androidMaterialYouMode =>
      defaultTargetPlatform == TargetPlatform.android;

  /// Pure Windows 11 Fluent Design 2 (Mica, 8px corners, Win11 Flyout) on Windows.
  static bool get windows11FluentMode =>
      defaultTargetPlatform == TargetPlatform.windows;

  /// True on platforms where heavy Liquid Glass / BackdropFilter should be off.
  static bool get disableLiquidGlass =>
      ios15NativeMode || androidMaterialYouMode;

  /// True when the iOS device supports hardware 3D Touch (e.g. iPhone 6s).
  static bool has3DTouch = false;

  /// Pending or incoming iOS 3D Touch Home Screen Quick Action type.
  static final quickAction = ValueNotifier<String?>(null);
  static bool _iosChannelBound = false;

  /// Scales Gaussian blur sigma for A9/legacy GPUs to keep locked 60fps.
  static double adaptiveBlurSigma(double standard) =>
      legacyIosMode ? (standard * 0.52).clamp(8.0, 16.0) : standard;

  /// Triggers native iOS Taptic Engine feedback on 3D Touch devices.
  static Future<void> taptic([String style = 'medium']) async {
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      try {
        await channel.invokeMethod<void>('tapticFeedback', {'style': style});
        return;
      } catch (_) {}
    }
    if (style == 'light' || style == 'selection') {
      await HapticFeedback.lightImpact();
    } else {
      await HapticFeedback.mediumImpact();
    }
  }

  static void _bindIosChannel() {
    if (_iosChannelBound || defaultTargetPlatform != TargetPlatform.iOS) return;
    _iosChannelBound = true;
    channel.setMethodCallHandler((call) async {
      if (call.method == 'quickAction' && call.arguments is String) {
        quickAction.value = call.arguments as String;
      }
    });
  }

  static Future<void> syncLanguage() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await channel.invokeMethod<void>('setAppLanguage', {
        'language': appLocale.languageCode,
      });
    } on PlatformException {
      return;
    } on MissingPluginException {
      return;
    }
  }

  static void updateWindowsAnimations(bool disabled) {
    _animationRevision++;
    windowsDisableAnimations.value = disabled;
  }

  static Future<void> refreshWindowsAnimations() async {
    final revision = ++_animationRevision;
    try {
      final disabled = await channel.invokeMethod<bool>('getDisableAnimations');
      if (disabled != null && revision == _animationRevision) {
        windowsDisableAnimations.value = disabled;
      }
    } on PlatformException {
      return;
    } on MissingPluginException {
      return;
    }
  }

  static var _televisionMode = false;
  static var _phoneMode = false;
  static var _orientation = PlayerOrientation.auto;
  static PlayerOrientation? _heldOrientation;

  static Future<AppDevice> detect({
    AppDevice fallback = const AppDevice(),
  }) async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        _bindIosChannel();
        try {
          final caps = await channel
              .invokeMapMethod<String, dynamic>('iosCapabilities')
              .timeout(const Duration(seconds: 2));
          if (caps != null) {
            has3DTouch = caps['forceTouch'] == true;
            legacyIosMode =
                caps['lowEndDevice'] == true || caps['lowPowerMode'] == true;
            ios15NativeMode = caps['ios15Native'] == true || legacyIosMode;
            if (legacyIosMode || ios15NativeMode) {
              // Ultra-lean decoded image cache for 2GB RAM / 16GB iPhone 6s
              // to prevent iOS 15 Jetsam OOM kills and keep 60fps scrolling.
              PaintingBinding.instance.imageCache
                ..maximumSizeBytes = 28 << 20
                ..maximumSize = 60;
            }
          }
          final pending = await channel
              .invokeMethod<String>('takeQuickAction')
              .timeout(const Duration(seconds: 1));
          if (pending != null && pending.isNotEmpty) {
            quickAction.value = pending;
          }
        } catch (_) {}
      }
      try {
        final info = await PackageInfo.fromPlatform();
        return AppDevice(version: info.version);
      } catch (_) {
        return fallback;
      }
    }
    try {
      final data = await channel
          .invokeMapMethod<String, dynamic>('deviceInfo')
          .timeout(const Duration(seconds: 2));
      final television = data?['television'];
      if (television is! bool) return fallback;
      final version = data?['version'];
      final compatible = data?['compatibleRendering'];
      return AppDevice(
        television: television,
        version: version is String && version.isNotEmpty
            ? version
            : fallback.version,
        usesCompatibleRendering: compatible is bool
            ? compatible
            : fallback.usesCompatibleRendering,
      );
    } on PlatformException {
      return fallback;
    } on MissingPluginException {
      return fallback;
    } on TimeoutException {
      return fallback;
    }
  }

  static const scaleAuto = 0;
  static const scaleSystem = -1;

  static Future<int?> interfaceScale() async {
    if (defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      return await channel.invokeMethod<int>('interfaceScale');
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  static Future<bool> setInterfaceScale(int value) async {
    if (defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      return await channel.invokeMethod<bool>('setInterfaceScale', {
            'value': value,
          }) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<bool> compatibleRendering() async {
    if (defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      return await channel.invokeMethod<bool>('compatibleRendering') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> setCompatibleRendering(bool enabled) async {
    if (defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      await channel.invokeMethod('setCompatibleRendering', {
        'enabled': enabled,
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> setTelevisionMode(bool enabled) async {
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      _televisionMode = enabled;
      return setPlayerOrientation(PlayerOrientation.auto);
    }
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await SystemChrome.setEnabledSystemUIMode(
        enabled ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
      );
    } catch (_) {}
    try {
      await channel.invokeMethod<void>('setTelevisionMode', {
        'enabled': enabled,
      });
    } catch (_) {}
  }

  static Future<void> setPhoneMode(bool enabled) {
    _phoneMode = enabled;
    return releaseOrientation();
  }

  static Future<void> releaseOrientation() => setPlayerOrientation(
    _phoneMode ? PlayerOrientation.lockedPortrait : PlayerOrientation.auto,
  );

  static Future<void> setPlayerOrientation(PlayerOrientation orientation) {
    _orientation = orientation;
    _heldOrientation = null;
    return defaultTargetPlatform == TargetPlatform.android
        ? _sendOrientation(orientation.name)
        : _preferOrientation(orientation);
  }

  static Future<void> holdOrientation({required bool landscape}) {
    _heldOrientation ??= _orientation;
    return defaultTargetPlatform == TargetPlatform.android
        ? _sendOrientation('hold')
        : _preferOrientation(
            landscape
                ? PlayerOrientation.lockedLandscape
                : PlayerOrientation.lockedPortrait,
          );
  }

  static Future<void> releaseHeldOrientation() async {
    final held = _heldOrientation;
    if (held == null) return;
    _heldOrientation = null;
    return defaultTargetPlatform == TargetPlatform.android
        ? _sendOrientation('release')
        : _preferOrientation(held);
  }

  static Future<void> _sendOrientation(String mode) async {
    try {
      await channel.invokeMethod<void>('setPlayerOrientation', {'mode': mode});
    } catch (_) {}
  }

  static Future<void> _preferOrientation(PlayerOrientation orientation) async {
    try {
      await SystemChrome.setPreferredOrientations(switch (_televisionMode
          ? PlayerOrientation.landscape
          : orientation) {
        PlayerOrientation.landscape ||
        PlayerOrientation.lockedLandscape => const [
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ],
        PlayerOrientation.portrait || PlayerOrientation.lockedPortrait =>
          const [DeviceOrientation.portraitUp],
        PlayerOrientation.auto => const [],
      });
    } catch (_) {}
  }

  static Future<double?> brightness() async {
    try {
      return await channel.invokeMethod<double>('getBrightness');
    } catch (_) {
      return null;
    }
  }

  static Future<void> setBrightness(double value) async {
    try {
      await channel.invokeMethod<void>('setBrightness', {'brightness': value});
    } catch (_) {}
  }

  static Future<void> resetBrightness() async {
    try {
      await channel.invokeMethod<void>('resetBrightness');
    } catch (_) {}
  }

  static Future<double?> volume() async {
    try {
      return await channel.invokeMethod<double>('volume');
    } catch (_) {
      return null;
    }
  }

  static Future<void> setVolume(double value) async {
    try {
      await channel.invokeMethod<void>('setVolume', {'volume': value});
    } catch (_) {}
  }

  static Future<String?> createDocument(String name, String mimeType) async {
    try {
      return await channel.invokeMethod<String>('createDocument', {
        'name': name,
        'mimeType': mimeType,
      });
    } on PlatformException catch (error) {
      throw AppFailure(error.message ?? tr('无法创建文件'));
    }
  }

  static Future<bool> requestVideoExport() async {
    try {
      return await channel.invokeMethod<bool>('requestVideoExport') ?? false;
    } on PlatformException catch (error) {
      throw AppFailure(error.message ?? tr('无法申请存储权限'));
    }
  }

  static Future<void> exportVideo(
    String source,
    String folder,
    String name,
  ) async {
    try {
      await channel.invokeMethod<void>('exportVideo', {
        'source': source,
        'folder': folder,
        'name': name,
      });
    } on PlatformException catch (error) {
      throw AppFailure(error.message ?? tr('导出失败'));
    }
  }

  static Future<void> deleteDocument(String uri) async {
    try {
      await channel.invokeMethod<bool>('deleteDocument', {'uri': uri});
    } catch (_) {}
  }

  static Future<({int level, bool charging})?> battery() async {
    try {
      final data = await channel.invokeMapMethod<String, dynamic>('battery');
      final level = data?['level'];
      if (level is! int) return null;
      return (level: level, charging: data?['charging'] == true);
    } catch (_) {
      return null;
    }
  }
}

enum PlayerOrientation {
  landscape,
  lockedLandscape,
  portrait,
  lockedPortrait,
  auto,
}
