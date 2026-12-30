import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/open_url.dart';
import '../../core/widgets.dart';
import 'update.dart';

/// Yangi versiya bo'lsa [child] o'rnida yangilash ekranini ko'rsatadi. Bosh
/// sahifada turadi: ustiga ochilgan sahifa (ovqat kiritish) bo'linmaydi.
class UpdateGate extends ConsumerStatefulWidget {
  const UpdateGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<UpdateGate> createState() => _UpdateGateState();
}

class _UpdateGateState extends ConsumerState<UpdateGate> {
  late final _lifecycle = AppLifecycleListener(
    onResume: () => ref.read(updateProvider.notifier).check(),
  );

  @override
  void initState() {
    super.initState();
    _lifecycle;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final update = ref.watch(updateProvider);
    return Stack(
      fit: StackFit.expand,
      children: [
        // Holati saqlanadi: "Keyinroq" dan keyin yozilgan matn joyida turadi
        Visibility(
          visible: update == null,
          maintainState: true,
          child: widget.child,
        ),
        if (update != null) _UpdateScreen(update),
      ],
    );
  }
}

class _UpdateScreen extends ConsumerStatefulWidget {
  const _UpdateScreen(this.update);

  final AppUpdate update;

  @override
  ConsumerState<_UpdateScreen> createState() => _UpdateScreenState();
}

class _UpdateScreenState extends ConsumerState<_UpdateScreen> {
  final _cancel = CancelToken();
  bool _busy = false;
  bool _failed = false;
  int _received = 0;
  int _total = 0;

  @override
  void initState() {
    super.initState();
    // Ostidagi maydonning klaviaturasi ochiq qolmasin
    FocusManager.instance.primaryFocus?.unfocus();
  }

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
        widget.update.latest,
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
  Widget build(BuildContext context) {
    final u = widget.update;
    String mb(int bytes) => (bytes / 1024 / 1024).toStringAsFixed(0);
    return AppBackground(
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 12,
                children: [
                  Icon(
                    Icons.system_update,
                    size: 56,
                    color: context.colors.link,
                  ),
                  Text(
                    'Yangi versiya chiqdi',
                    textAlign: TextAlign.center,
                    style: context.text.titleLarge,
                  ),
                  Text(
                    '${u.installed} → ${u.latest}',
                    style: context.text.titleMedium,
                  ),
                  Text(
                    u.required
                        ? 'Bu versiya endi ishlamaydi. Davom etish uchun ilovani yangilang.'
                        : "Ilovani yangilab olishni tavsiya qilamiz. Hozirgi versiya ham ishlayveradi.",
                    textAlign: TextAlign.center,
                    style: context.text.bodyMedium!.copyWith(
                      color: context.colors.inkMuted,
                    ),
                  ),
                  const SizedBox(height: 4),
                  if (_busy) ...[
                    LinearProgressIndicator(
                      value: _total > 0 ? _received / _total : null,
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(4),
                      semanticsLabel: 'Yuklanmoqda',
                    ),
                    Text(
                      _total > 0
                          ? 'Yuklanmoqda: ${mb(_received)} / ${mb(_total)} MB'
                          : 'Yuklanmoqda…',
                      style: context.text.bodySmall,
                    ),
                  ] else ...[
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
                  if (!u.required)
                    TextButton(
                      onPressed: ref.read(updateProvider.notifier).later,
                      child: const Text('Keyinroq'),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
