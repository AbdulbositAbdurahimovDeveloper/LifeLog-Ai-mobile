import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ui.dart';
import 'camera_screen.dart';

/// Kamera (ilova ichida) yoki galereyadan rasm. Server JPEG/PNG, 10 MB gacha
/// qabul qiladi: kamera 720p da oladi, galereya rasmi kichraytiriladi.
Future<List<XFile>> pickPhotos(
  BuildContext context,
  ImageSource source,
  int max,
) async {
  if (source == ImageSource.camera) {
    final shot = await Navigator.push<XFile>(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => const CameraScreen(),
      ),
    );
    return [?shot];
  }
  const size = 1280.0;
  const quality = 82;
  final picker = ImagePicker();
  try {
    if (source == ImageSource.gallery && max > 1) {
      final list = await picker.pickMultiImage(
        maxWidth: size,
        maxHeight: size,
        imageQuality: quality,
        limit: max,
      );
      return list.take(max).toList();
    }
    final one = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: size,
      maxHeight: size,
      imageQuality: quality,
    );
    return [?one];
  } catch (_) {
    if (context.mounted) {
      context.toast("Rasmni ochib bo'lmadi. Ruxsatlarni tekshiring.");
    }
    return const [];
  }
}
