import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/icons.dart';
import '../../app/theme.dart';
import '../../core/ui.dart';
import '../../core/widgets.dart';
import 'update.dart';
import 'update_button.dart';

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
    final show = update != null && update.showScreen;
    return Stack(
      fit: StackFit.expand,
      children: [
        // Holati saqlanadi: "Keyinroq" dan keyin yozilgan matn joyida turadi
        Visibility(visible: !show, maintainState: true, child: widget.child),
        if (show) _UpdateScreen(update),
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
  @override
  void initState() {
    super.initState();
    // Ostidagi maydonning klaviaturasi ochiq qolmasin
    FocusManager.instance.primaryFocus?.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.update;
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
                    AppIcons.systemUpdate,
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
                        : "Yangilab olishni tavsiya qilamiz. Keyinroq Profil bo'limidan ham yangilasa bo'ladi.",
                    textAlign: TextAlign.center,
                    style: context.muted,
                  ),
                  const SizedBox(height: 4),
                  UpdateButton(version: u.latest),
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
