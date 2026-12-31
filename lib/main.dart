import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/platform.dart';
import 'app/theme.dart';
import 'app/theme_mode.dart';
import 'core/api_error.dart';
import 'core/glass.dart';
import 'core/widgets.dart';
import 'features/auth/auth_controller.dart';
import 'features/auth/login_screen.dart';
import 'features/home/home_shell.dart';
import 'features/update/update_screen.dart';

Future<void> main() async {
  if (liquidGlass) await prepareGlass();
  // Xatoda o'zi qayta urinmaydi: odam "Qayta urinish" ni bosadi
  runApp(ProviderScope(retry: (_, _) => null, child: const CalorieApp()));
}

class CalorieApp extends ConsumerStatefulWidget {
  const CalorieApp({super.key});

  @override
  ConsumerState<CalorieApp> createState() => _CalorieAppState();
}

class _CalorieAppState extends ConsumerState<CalorieApp> {
  final _navigator = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    // Seans tugasa ochiq turgan sahifa va varaqlar kirish ekranini to'smasin
    ref.listen(authProvider, (previous, next) {
      if (previous?.value != null && next.value == null) {
        _navigator.currentState?.popUntil((route) => route.isFirst);
      }
    });
    final app = MaterialApp(
      navigatorKey: _navigator,
      title: 'LifeLog AI',
      debugShowCheckedModeBanner: false,
      theme: appTheme(Brightness.light),
      darkTheme: appTheme(Brightness.dark),
      themeMode: ref.watch(themeModeProvider),
      builder: liquidGlass ? glassBridge : null,
      home: const UpdateGate(child: _Home()),
    );
    return liquidGlass ? glassRoot(app) : app;
  }
}

/// Seans holatiga qarab: yuklanish, kirish yoki bosh sahifa.
class _Home extends ConsumerWidget {
  const _Home();

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      switch (ref.watch(authProvider)) {
        AsyncValue(isLoading: true) => const AppBackground(
          child: Center(child: CircularProgressIndicator.adaptive()),
        ),
        AsyncError(:final error) => _StartError(error),
        AsyncValue(value: _?) => const HomeShell(),
        _ => const LoginScreen(),
      };
}

/// Ilova ochilganda server javob bermadi. Seans saqlangan, qayta kirish shart emas.
class _StartError extends ConsumerWidget {
  const _StartError(this.error);

  final Object error;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AppBackground(
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 12,
            children: [
              ErrorText(errorMessage(error)),
              PrimaryButton(
                label: 'Qayta urinish',
                onPressed: () => ref.invalidate(authProvider),
              ),
              TextButton(
                onPressed: () => ref.read(authProvider.notifier).logout(),
                child: const Text('Boshqa hisob bilan kirish'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
