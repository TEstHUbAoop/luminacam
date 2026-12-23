import 'package:gal/gal.dart';

/// Saves full-resolution photos and videos directly to the device Camera Roll.
class GalleryExporter {
  GalleryExporter._();

  static Future<bool> ensurePermission() async {
    final has = await Gal.hasAccess(toAlbum: true);
    if (has) return true;
    return Gal.requestAccess(toAlbum: true);
  }

  static Future<void> savePhoto(String filePath) async {
    final granted = await ensurePermission();
    if (!granted) {
      throw StateError('Photo library permission denied');
    }
    await Gal.putImage(filePath, album: 'LuminaCam');
  }

  static Future<void> saveVideo(String filePath) async {
    final granted = await ensurePermission();
    if (!granted) {
      throw StateError('Photo library permission denied');
    }
    await Gal.putVideo(filePath, album: 'LuminaCam');
  }
}
