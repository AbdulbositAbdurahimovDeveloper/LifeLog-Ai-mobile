import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/open_url.dart';
import '../../core/widgets.dart';
import 'update.dart';

/// "Yangilash": APK ni yuklaydi va o'rnatish oynasini ochadi. Yuklanmasa,
/// qayta urinish va brauzer havolasi chiqadi. iPhone'da tugma o'rniga
/// noutbuk orqali yangilash yo'li yoziladi.
class UpdateButton extends ConsumerStatefulWidget {
  const UpdateButton({super.key, required this.version});

  final String version;

  @override
  ConsumerState<UpdateButton> createState() => _UpdateButtonState();
}

class _UpdateButtonState extends ConsumerState<UpdateButton> {
  final _cancel = CancelToken();
  bool _busy = false;
  bool _failed = false;
  int _received = 0;
  int _total = 0;

  @override
  void dispose() {
    _cancel.cancel();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() {
      _busy = true;
      _failed = false;
      _received = _total = 0;
    });
    var failed = false;
    try {
      final path = await ref.read(apkDownloadProvider)(
        widget.version,
        cancel: _cancel,
        onProgress: (received, total) {
          if (!mounted) return;
          setState(() {
            _received = received;
            _total = total;
          });
        },
      );
      if (!mounted) return;
      await installApk(path);
    } catch (e) {
      debugPrint('Yangilash: $e');
      failed = true;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _failed = failed;
    });
  }

  Future<void> _openBrowser() async {
    try {
      await ref.read(openUrlProvider)(Uri.parse('$releasesUrl/latest'));
    } catch (e) {
      debugPrint('Brauzer ochilmadi: $e');
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    spacing: 12,
    children: updatesFromLaptop
        ? [
            Text(
              "iPhone'ni kabel bilan noutbukka ulang va noutbukda Ctrl+Alt+I ni bosing.",
              textAlign: TextAlign.center,
              style: context.text.bodyMedium,
            ),
          ]
        : _busy
        ? [
            LinearProgressIndicator(
              value: _total > 0 ? _received / _total : null,
              minHeight: 8,
              borderRadius: BorderRadius.circular(4),
              semanticsLabel: 'Yuklanmoqda',
            ),
            Text(
              _total > 0
                  ? 'Yuklanmoqda: ${formatMb(_received)} / ${formatMb(_total)} MB'
                  : 'Yuklanmoqda…',
              style: context.text.bodySmall,
            ),
          ]
        : [
            if (_failed)
              const ErrorText(
                "Yuklab bo'lmadi. Internetni tekshirib, qayta urinib ko'ring.",
              ),
            PrimaryButton(
              label: _failed ? 'Qayta urinish' : 'Yangilash',
              onPressed: _start,
            ),
            if (_failed)
              TextButton(
                onPressed: _openBrowser,
                child: const Text('Brauzerda yuklab olish'),
              ),
          ],
  );
}
