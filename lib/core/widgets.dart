import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app/platform.dart';
import '../app/theme.dart';
import 'glass.dart';

/// Hamma ekranning foni: uchta yumshoq yorug'lik, ustida [child].
class AppBackground extends StatelessWidget {
  const AppBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    BoxDecoration orb(Alignment center, double radius, Color color) =>
        BoxDecoration(
          gradient: RadialGradient(
            center: center,
            radius: radius,
            colors: [color, color.withValues(alpha: 0)],
          ),
        );
    final page = Scaffold(
      body: DecoratedBox(
        decoration: orb(const Alignment(-.76, -.84), .9, c.orbs[0]),
        child: DecoratedBox(
          decoration: orb(const Alignment(.84, -.56), 1, c.orbs[1]),
          child: DecoratedBox(
            decoration: orb(const Alignment(.1, 1.1), 1.1, c.orbs[2]),
            child: SizedBox.expand(child: child),
          ),
        ),
      ),
    );
    if (!liquidGlass) return page;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: statusBarStyle(context),
      child: page,
    );
  }
}

/// "Shisha" kartochka. Orqasida faqat yumshoq gradient bor, shuning uchun blur
/// ko'zga ko'rinmaydi va telefonni bekorga qiynamaslik uchun qo'yilmagan.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (liquidGlass) {
      return Container(
        width: double.infinity,
        padding: padding,
        // Soyasiz: superellips soyasining blur'i aylantirishni sekinlatadi
        decoration: ShapeDecoration(
          color: c.card,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(28),
            side: BorderSide(color: c.border),
          ),
        ),
        child: Material(type: MaterialType.transparency, child: child),
      );
    }
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.border),
        boxShadow: [
          BoxShadow(
            color: c.shadow,
            blurRadius: 24,
            // Kartochka yarim shaffof: soya faqat tashqarida chizilsin
            blurStyle: BlurStyle.outer,
          ),
        ],
      ),
      // Bosish effekti kartochka foni ostida qolib ketmasin
      child: Material(type: MaterialType.transparency, child: child),
    );
  }
}

/// Asosiy tugma. [busy] paytida bosilmaydi va aylana ko'rsatadi.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: busy ? null : onPressed,
    child: busy
        ? SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: AppColors.onAccent,
              semanticsLabel: label,
            ),
          )
        : Text(label),
  );
}

class ErrorText extends StatelessWidget {
  const ErrorText(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Text(
      message,
      textAlign: TextAlign.center,
      style: context.text.bodySmall!.copyWith(color: context.colors.danger),
    ),
  );
}
