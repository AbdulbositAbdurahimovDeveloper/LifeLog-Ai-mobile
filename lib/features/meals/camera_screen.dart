import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/icons.dart';
import '../../app/platform.dart';
import '../../core/glass.dart';
import '../../core/ui.dart';

/// Ilova ichidagi kamera: rasmga olinadi va shu yerning o'zida davom etiladi.
/// Natija: olingan rasm yoki `null` (yopildi).
class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {
  CameraController? _camera;
  String? _error;
  bool _flash = true;
  bool _taking = false;

  // Ilova ko'rinmay qolsa kamera bo'shatiladi: boshqa ilovalarga kerak
  late final _lifecycle = AppLifecycleListener(onHide: _close, onShow: _open);

  @override
  void initState() {
    super.initState();
    _lifecycle;
    _open();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _camera?.dispose();
    super.dispose();
  }

  void _close() {
    final camera = _camera;
    if (camera == null) return;
    setState(() => _camera = null);
    camera.dispose();
  }

  Future<void> _open() async {
    if (_camera != null) return;
    CameraController? camera;
    try {
      final all = await availableCameras();
      if (!mounted || _camera != null) return;
      camera = CameraController(
        all.firstWhere(
          (c) => c.lensDirection == CameraLensDirection.back,
          orElse: () => all.first,
        ),
        // 1280x720: serverga shundan kattasi kerak emas
        ResolutionPreset.high,
        enableAudio: false,
      );
      _camera = camera;
      await camera.initialize();
      // Ochilguncha ekran yopilgan yoki ilova yashirilgan bo'lishi mumkin
      if (!mounted || _camera != camera) return;
      await _applyFlash(camera);
      if (mounted) setState(() => _error = null);
    } catch (e) {
      if (_camera == camera) _camera = null;
      camera?.dispose();
      if (!mounted) return;
      setState(
        () => _error = e is CameraException && e.code.contains('AccessDenied')
            ? "Kameraga ruxsat berilmagan. Telefon sozlamalarida ilovaga "
                  'kamera ruxsatini yoqing yoki rasmni galereyadan tanlang.'
            : "Kamerani ochib bo'lmadi. Rasmni galereyadan tanlang.",
      );
    }
  }

  /// Chirog'i yo'q kamerada xato beradi: rasmga olishga xalaqit bermaydi.
  Future<void> _applyFlash(CameraController camera) async {
    try {
      await camera.setFlashMode(_flash ? FlashMode.auto : FlashMode.off);
    } catch (_) {}
  }

  Future<void> _shoot() async {
    final camera = _camera;
    if (camera == null || _taking) return;
    setState(() => _taking = true);
    try {
      final photo = await camera.takePicture();
      if (mounted) Navigator.pop(context, photo);
    } catch (_) {
      if (!mounted) return;
      setState(() => _taking = false);
      context.toast("Rasmga olib bo'lmadi. Qayta urinib ko'ring.");
    }
  }

  @override
  Widget build(BuildContext context) {
    final camera = _camera;
    final ready = camera != null && camera.value.isInitialized;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _TopButton(
                  label: 'Yopish',
                  icon: AppIcons.close,
                  onPressed: () => Navigator.pop(context),
                ),
                if (ready)
                  _TopButton(
                    label: _flash ? "Chiroqni o'chirish" : 'Chiroqni yoqish',
                    icon: _flash ? AppIcons.flashAuto : AppIcons.flashOff,
                    onPressed: () {
                      setState(() => _flash = !_flash);
                      _applyFlash(camera);
                    },
                  ),
              ],
            ),
            Expanded(
              child: Center(
                child: _error != null
                    ? Padding(
                        padding: const EdgeInsets.all(32),
                        child: Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white),
                        ),
                      )
                    : ready
                    ? CameraPreview(camera)
                    : const CircularProgressIndicator(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              // Xatoda tugma yo'q, lekin joyi saqlanadi
              child: SizedBox.square(
                dimension: 76,
                child: ready
                    ? IconButton(
                        tooltip: 'Rasmga olish',
                        onPressed: _taking ? null : _shoot,
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white,
                          disabledBackgroundColor: Colors.white38,
                          side: const BorderSide(
                            color: Colors.white38,
                            width: 6,
                          ),
                        ),
                        icon: const SizedBox.shrink(),
                      )
                    : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TopButton extends StatelessWidget {
  const _TopButton({
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => liquidGlass
      ? Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: GlassCircleButton(
            icon: icon,
            label: label,
            color: Colors.white,
            onPressed: onPressed,
          ),
        )
      : IconButton(
          tooltip: label,
          color: Colors.white,
          onPressed: onPressed,
          icon: Icon(icon),
        );
}
