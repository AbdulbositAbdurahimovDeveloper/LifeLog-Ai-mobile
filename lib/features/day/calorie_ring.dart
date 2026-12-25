import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/format.dart';

/// Bugun yeyilgan kaloriya va kunlik norma halqasi.
class CalorieRing extends StatelessWidget {
  const CalorieRing({super.key, required this.kcal, required this.target});

  final num kcal;
  final num? target;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final max = target ?? 0;
    final over = max > 0 && kcal > max;
    final ratio = max > 0 ? min(kcal / max, 1.0) : 0.0;
    final label = target == null ? 'kcal' : '${formatKcal(max)} kcal dan';

    return Semantics(
      label: '${formatKcal(kcal)} $label',
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: ratio),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 600),
        curve: const Cubic(.2, .8, .2, 1),
        builder: (_, value, child) => CustomPaint(
          painter: _RingPainter(
            value,
            track: c.hairline,
            bar: over ? c.danger : AppColors.accent,
          ),
          child: child,
        ),
        child: SizedBox.square(
          dimension: 190,
          child: Padding(
            padding: const EdgeInsets.all(26),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 4,
                children: [
                  Text(
                    formatKcal(kcal),
                    style: context.text.displayLarge!.copyWith(
                      color: over ? c.danger : null,
                    ),
                  ),
                  Text(
                    label,
                    style: context.text.labelSmall!.copyWith(color: c.inkMuted),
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

class _RingPainter extends CustomPainter {
  const _RingPainter(this.ratio, {required this.track, required this.bar});

  static const _stroke = 14.0;
  final double ratio;
  final Color track, bar;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(_stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, 2 * pi, false, paint..color = track);
    if (ratio > 0) {
      canvas.drawArc(rect, -pi / 2, 2 * pi * ratio, false, paint..color = bar);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.ratio != ratio || old.track != track || old.bar != bar;
}
