import 'dart:io' show Directory, File;
import 'dart:typed_data';
import 'package:flutter/services.dart' show MethodChannel;
import 'package:path_provider/path_provider.dart';

enum SocialPlatform {
  instagram(
    'Instagram',
    <String>['com.instagram.android'],
  ),
  threads(
    'Threads',
    <String>['com.instagram.barcelona'],
  ),
  tiktok(
    'TikTok',
    <String>['com.zhiliaoapp.musically', 'com.ss.android.ugc.trill'],
  );

  const SocialPlatform(this.label, this.androidPackages);

  final String label;
  final List<String> androidPackages;
}

class SocialShareService {
  SocialShareService._();

  static const MethodChannel _channel =
      MethodChannel('com.tonecam.tonecam/social_share');

  static Future<String> shareImageBytes({
    required Uint8List jpegBytes,
    required SocialPlatform platform,
  }) async {
    final tempDir = await getTemporaryDirectory();
    final shareDir = Directory('${tempDir.path}/share');
    if (!shareDir.existsSync()) {
      await shareDir.create(recursive: true);
    }

    final file = File('${shareDir.path}/tonecam_share.jpg');
    await file.writeAsBytes(jpegBytes, flush: true);

    final status = await _channel.invokeMethod<String>(
      'shareImage',
      <String, dynamic>{
        'filePath': file.path,
        'packages': platform.androidPackages,
        'chooserTitle': 'Bagikan ke ${platform.label}',
      },
    );
    return status ?? 'chooser';
  }
}
