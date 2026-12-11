import 'package:flutter/services.dart'
    show MethodChannel, MissingPluginException, PlatformException;

class CameraHardwareService {
  CameraHardwareService._();

  static const MethodChannel _channel =
      MethodChannel('com.tonecam.tonecam/camera_hardware');

  static Future<void> setScreenBrightness(double brightness) async {
    try {
      await _channel.invokeMethod<void>(
        'setScreenBrightness',
        <String, dynamic>{'brightness': brightness.clamp(0.0, 1.0)},
      );
    } on MissingPluginException {
      // Aman saat berjalan di unit test.
    } on PlatformException {
      // Abaikan jika perangkat menolak ubah kecerahan jendela.
    }
  }

  static Future<void> restoreScreenBrightness() async {
    try {
      await _channel.invokeMethod<void>(
        'setScreenBrightness',
        <String, dynamic>{'brightness': -1.0},
      );
    } on MissingPluginException {
      // Aman saat berjalan di unit test.
    } on PlatformException {
      // Abaikan error platform.
    }
  }

  static Future<void> playShutterSound() async {
    try {
      await _channel.invokeMethod<void>('playShutterSound');
    } on MissingPluginException {
      // Aman saat berjalan di unit test.
    } on PlatformException {
      // Abaikan jika suara shutter gagal diputar.
    }
  }

  static Future<void> startBackgroundExport() async {
    try {
      await _channel.invokeMethod<bool>('startBackgroundExport');
    } on MissingPluginException {
      // Aman saat berjalan di unit test.
    } on PlatformException {
      // Abaikan jika foreground service ditolak sistem.
    }
  }

  static Future<void> stopBackgroundExport() async {
    try {
      await _channel.invokeMethod<bool>('stopBackgroundExport');
    } on MissingPluginException {
      // Aman saat berjalan di unit test.
    } on PlatformException {
      // Abaikan error platform saat hentikan service.
    }
  }
}
