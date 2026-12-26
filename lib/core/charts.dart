import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';

/// Ustunli grafik: bosib tanlanadi, ixtiyoriy norma chizig'i.
class BarChart extends StatelessWidget {
  const BarChart({
    super.key,
    required this.values,
    required this.labels,
    required this.semantics,
    required this.selected,
    required this.onSelect,
    this.line,
    this.height = 180,
  });

  final List<num> values;

  /// Ustun ostidagi yozuv. Bo'sh satr: yozuv chizilmaydi.
  final List<String> labels;

  /// Ekran o'quvchi uchun har bir ustun matni.
  final List<String> semantics;
  final int selected;
  final ValueChanged<int> onSelect;
  final num? line;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final top = max(1, [...values, line ?? 0].reduce(max) * 1.1);
    final dense = values.length > 14;
    return SizedBox(
      height: height,
      child: Stack(
        children: [
          if (line != null)
            Positioned(
              left: 0,
              right: 0,
              bottom: 20 + (height - 20) * line! / top,
              child: Container(height: 1.5, color: c.inkMuted),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: dense ? 1 : 6,
            children: [
              for (var i = 0; i < values.length; i++)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: i == selected,
                    label: semantics[i],
                    excludeSemantics: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onSelect(i),
                      child: Column(
                        children: [
                          Expanded(
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: FractionallySizedBox(
                                heightFactor: max(values[i] / top, .012),
                                widthFactor: 1,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: _color(c, i),
                                    borderRadius: BorderRadius.vertical(
                                      top: Radius.circular(dense ? 2 : 6),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          SizedBox(
                            height: 20,
                            child: OverflowBox(
                              maxWidth: 48,
                              child: Text(
                                labels[i],
                                maxLines: 1,
                                textScaler: TextScaler.noScaling,
                                style: context.text.labelSmall!.copyWith(
                                  color: i == selected ? c.ink : c.inkMuted,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Color _color(AppColors c, int i) {
    final over = line != null && line! > 0 && values[i] > line!;
    final base = over ? c.danger : AppColors.accent;
    return i == selected ? base : base.withValues(alpha: .4);
  }
}

/// Chiziqli grafik (vazn): oxirgi nuqta ajratilgan.
class LineChart extends StatelessWidget {
  const LineChart({super.key, required this.values, this.height = 160});

  final List<num> values;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    width: double.infinity,
    child: CustomPaint(
      painter: _LinePainter(values, AppColors.accent, context.colors.ink),
    ),
  );
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.values, this.line, this.dot);

  final List<num> values;
  final Color line, dot;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final low = values.reduce(min), high = values.reduce(max);
    final span = max(high - low, 1);
    final middle = (high + low) / 2;
    Offset at(int i) => Offset(
      8 + (size.width - 16) * i / (values.length - 1),
      size.height / 2 - (values[i] - middle) / span * (size.height - 24),
    );
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < values.length; i++) {
      path.lineTo(at(i).dx, at(i).dy);
    }
    final area = Path.from(path)
      ..lineTo(at(values.length - 1).dx, size.height)
      ..lineTo(at(0).dx, size.height)
      ..close();
    canvas.drawPath(area, Paint()..color = line.withValues(alpha: .14));
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..color = line,
    );
    canvas.drawCircle(at(values.length - 1), 5, Paint()..color = dot);
  }

  @override
  bool shouldRepaint(_LinePainter old) => old.values != values;
}
