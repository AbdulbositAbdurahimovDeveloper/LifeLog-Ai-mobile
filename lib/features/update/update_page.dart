import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/open_url.dart';
import '../../core/ui.dart';
import 'update.dart';
import 'update_button.dart';

/// Yangilanish belgisi: "sms kelgandagi" qizil 1.
class UpdateBadge extends ConsumerWidget {
  const UpdateBadge({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(updateProvider.select((u) => u?.available ?? false))
      ? Badge(
          backgroundColor: context.colors.danger,
          textColor: Colors.white,
          label: const Text('1', semanticsLabel: 'Yangilanish bor'),
          child: child,
        )
      : child;
}

/// Profil → "Ilovani yangilash": versiyalar, hajmi, tavsifi va havola.
class UpdatePage extends ConsumerWidget {
  const UpdatePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(updateProvider);
    if (u == null) {
      return const AppPage(title: 'Ilovani yangilash', children: []);
    }
    final release = ref.watch(releaseInfoProvider(u.latest));
    final bytes = release.value?.apkBytes;
    return AppPage(
      title: 'Ilovani yangilash',
      onRefresh: () async {
        await ref.read(updateProvider.notifier).check();
        ref.invalidate(releaseInfoProvider);
      },
      children: [
        Section(
          title: u.available
              ? 'Yangi versiya chiqdi'
              : "Eng yangi versiya o'rnatilgan",
          children: [
            RowTile(title: 'Sizdagi versiya', value: u.installed),
            if (u.available) ...[
              RowTile(title: 'Yangi versiya', value: u.latest),
              if (bytes != null && !updatesFromLaptop)
                RowTile(title: 'Hajmi', value: '${formatMb(bytes)} MB'),
              UpdateButton(version: u.latest),
            ],
          ],
        ),
        const SizedBox(height: 12),
        Section(
          title: '${u.latest} haqida',
          children: [
            switch (release) {
              AsyncValue(:final value?) => Text(
                value.notes,
                style: context.text.bodyMedium,
              ),
              AsyncValue(isLoading: true) => const Center(
                child: CircularProgressIndicator(),
              ),
              _ => Text(
                updatesFromLaptop
                    ? "Tavsifni yuklab bo'lmadi."
                    : "Tavsifni yuklab bo'lmadi. Uni yuklab olish sahifasida ko'rsa bo'ladi.",
                style: context.muted,
              ),
            },
            // U yerda faqat APK bor
            if (!updatesFromLaptop)
              OutlinedButton.icon(
                onPressed: () => runSafely(
                  context,
                  () => ref.read(openUrlProvider)(
                    Uri.parse('$releasesUrl/tag/v${u.latest}'),
                  ),
                ),
                icon: const Icon(Icons.open_in_new),
                label: const Text('Yuklab olish sahifasi'),
              ),
          ],
        ),
      ],
    );
  }
}
