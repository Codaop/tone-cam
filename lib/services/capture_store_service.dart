import 'dart:io' show Directory, File;
import 'dart:typed_data';
import 'package:path_provider/path_provider.dart';
import 'package:tonecam/models/captured_photo.dart';
import 'package:tonecam/services/preferences_service.dart';

class CaptureStoreService {
  CaptureStoreService(this._prefsService);

  final PreferencesService _prefsService;

  Future<Directory> _ensureStoreDir() async {
    final docsDir = await getApplicationDocumentsDirectory();
    final dir = Directory('${docsDir.path}/tonecam_gallery');
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  List<CapturedPhoto> loadCapturedPhotos() {
    final stored = _prefsService.loadCapturedPhotos();
    return stored
        .where((item) => item.filePath.isNotEmpty && File(item.filePath).existsSync())
        .toList();
  }

  Future<CapturedPhoto> saveCapturedBytes(
    Uint8List jpegBytes,
    String recipeCode,
  ) async {
    final dir = await _ensureStoreDir();
    final now = DateTime.now();
    final id = '${now.microsecondsSinceEpoch}';
    final filePath = '${dir.path}/tonecam_$id.jpg';
    final file = File(filePath);
    await file.writeAsBytes(jpegBytes, flush: true);

    final entry = CapturedPhoto(
      id: id,
      filePath: filePath,
      capturedAt: now,
      recipeCode: recipeCode,
    );

    final list = loadCapturedPhotos();
    list.insert(0, entry);
    await _prefsService.saveCapturedPhotos(list);
    return entry;
  }

  Future<void> deleteCapturedPhoto(String id) async {
    final list = loadCapturedPhotos();
    final remaining = <CapturedPhoto>[];
    for (final item in list) {
      if (item.id == id) {
        try {
          final file = File(item.filePath);
          if (file.existsSync()) {
            await file.delete();
          }
        } catch (_) {
          // Tetap hapus entri metadata meski file sudah tidak ada.
        }
      } else {
        remaining.add(item);
      }
    }
    await _prefsService.saveCapturedPhotos(remaining);
  }
}
