import 'dart:math';

import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import 'format.dart';

/// Surib tanlanadigan sonning ko'rinishi.
enum PickerKind {
  /// Yotiq chizg'ich, son tepasida: vazn, kaloriya.
  ruler,

  /// Tik chizg'ich, son chapda: bo'y.
  height,

  /// Aylanadigan ro'yxat: yosh.
  wheel,
}

typedef NumberSpec = ({
  PickerKind kind,
  String label,
  String unit,
  double min,
  double max,

  /// Hali tanlanmagan bo'lsa shundan boshlanadi.
  double start,
  double step,

  /// Har nechanchi chiziq uzun va soni yozilgan.
  int major,
});

/// Klaviaturasiz son tanlash. [value] chizig'iga tushmasa ham (masalan 2 193)
/// surilmaguncha o'zgarmaydi.
class NumberPicker extends StatefulWidget {
  const NumberPicker({
    super.key,
    required this.spec,
    required this.value,
    required this.onChanged,
  });

  final NumberSpec spec;
  final num value;
  final ValueChanged<num> onChanged;

  @override
  State<NumberPicker> createState() => _NumberPickerState();
}

class _NumberPickerState extends State<NumberPicker> {
  static const _gap = 12.0;
  static const _row = 68.0;

  /// Tez aylantirilganda telefon har chiziqda emas, sezilarli oraliqda titraydi.
  final _sinceHaptic = Stopwatch()..start();
  late final double _extent;
  late final int _last;
  late final ScrollController _scroll;
  late int _index;

  NumberSpec get _spec => widget.spec;

  @override
  void initState() {
    super.initState();
    _extent = _spec.kind == PickerKind.wheel ? _row : _gap;
    _last = ((_spec.max - _spec.min) / _spec.step).round();
    final at = ((widget.value - _spec.min) / _spec.step)
        .clamp(0, _last)
        .toDouble();
    _index = at.round();
    _scroll = _spec.kind == PickerKind.wheel
        ? FixedExtentScrollController(initialItem: _index)
        : ScrollController(initialScrollOffset: at * _extent);
    _scroll.addListener(_moved);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  num _at(int index) {
    final tenths = ((_spec.min + index * _spec.step) * 10).round();
    return tenths % 10 == 0 ? tenths ~/ 10 : tenths / 10;
  }

  void _moved() {
    final index = (_scroll.offset / _extent).round().clamp(0, _last);
    if (index == _index) return;
    _index = index;
    if (_sinceHaptic.elapsedMilliseconds > 40) {
      _sinceHaptic.reset();
      HapticFeedback.selectionClick();
    }
    widget.onChanged(_at(index));
  }

  /// Ekran o'qigich uchun: bittalab.
  void _nudge(int by) =>
      _scroll.jumpTo((_index + by).clamp(0, _last) * _extent);

  String _text(num n) => '${formatNumber(n)} ${_spec.unit}';

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    slider: true,
    label: _spec.label,
    value: _text(widget.value),
    increasedValue: _text(_at(min(_index + 1, _last))),
    decreasedValue: _text(_at(max(_index - 1, 0))),
    onIncrease: () => _nudge(1),
    onDecrease: () => _nudge(-1),
    child: ExcludeSemantics(
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.2,
        child: switch (_spec.kind) {
          PickerKind.ruler => Column(
            children: [
              const SizedBox(height: 16),
              _number(context),
              const SizedBox(height: 28),
              SizedBox(height: 150, child: _ruler(Axis.horizontal)),
            ],
          ),
          PickerKind.height => SizedBox(
            height: _tall(context),
            child: Stack(
              children: [
                Positioned.fill(child: _ruler(Axis.vertical)),
                // Son ustidan ham surilsin
                Positioned.fill(
                  child: IgnorePointer(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: _number(context),
                    ),
                  ),
                ),
              ],
            ),
          ),
          PickerKind.wheel => SizedBox(
            height: min(_tall(context), _row * 5),
            child: _wheel(context),
          ),
        },
      ),
    ),
  );

  double _tall(BuildContext context) =>
      (MediaQuery.sizeOf(context).height * .5).clamp(260, 460);

  Widget _number(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text.rich(
      TextSpan(
        text: formatNumber(widget.value),
        children: [
          TextSpan(
            text: ' ${_spec.unit}',
            style: context.text.titleMedium!.copyWith(
              color: context.colors.inkMuted,
            ),
          ),
        ],
      ),
      maxLines: 1,
      style: context.text.displayLarge!.copyWith(fontSize: 60),
    ),
  );

  Widget _ruler(Axis axis) => LayoutBuilder(
    builder: (context, box) {
      final horizontal = axis == Axis.horizontal;
      final view = horizontal ? box.maxWidth : box.maxHeight;
      final length = _last * _extent + view;
      final c = context.colors;
      return CustomPaint(
        painter: _RulerPainter(
          scroll: _scroll,
          axis: axis,
          gap: _extent,
          last: _last,
          major: _spec.major,
          label: (i) => formatNumber(_at(i)),
          ink: c.inkMuted,
          accent: c.link,
          style: context.text.bodyMedium!.copyWith(color: c.inkMuted),
          scaler: MediaQuery.textScalerOf(context),
        ),
        child: SingleChildScrollView(
          controller: _scroll,
          scrollDirection: axis,
          physics: const _SnapPhysics(_gap),
          child: SizedBox(
            width: horizontal ? length : box.maxWidth,
            height: horizontal ? box.maxHeight : length,
          ),
        ),
      );
    },
  );

  Widget _wheel(BuildContext context) {
    final c = context.colors;
    final style = context.text.displayLarge!.copyWith(fontSize: 52);
    return Stack(
      alignment: Alignment.center,
      children: [
        ListWheelScrollView.useDelegate(
          controller: _scroll,
          itemExtent: _row,
          physics: const FixedExtentScrollPhysics(),
          // Tekis: kattaligi markazga yaqinligidan o'zgaradi
          diameterRatio: 100,
          childDelegate: ListWheelChildBuilderDelegate(
            childCount: _last + 1,
            builder: (context, index) => AnimatedBuilder(
              animation: _scroll,
              builder: (context, _) {
                final at = _scroll.hasClients && _scroll.position.hasPixels
                    ? _scroll.offset / _row
                    : _index.toDouble();
                final far = (index - at).abs();
                return Center(
                  child: Transform.scale(
                    scale: max(.45, 1 - far * .27),
                    child: Text(
                      formatNumber(_at(index)),
                      style: style.copyWith(
                        color: Color.lerp(
                          c.ink,
                          c.inkMuted,
                          min(1, far),
                        )!.withValues(alpha: max(.35, 1 - far * .3)),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        IgnorePointer(
          child: Padding(
            padding: const EdgeInsets.only(left: 160),
            child: Text(
              _spec.unit,
              style: context.text.titleMedium!.copyWith(color: c.inkMuted),
            ),
          ),
        ),
      ],
    );
  }
}

/// Chizg'ich doim chiziq ustida to'xtaydi.
class _SnapPhysics extends ClampingScrollPhysics {
  const _SnapPhysics(this.gap, {super.parent});

  final double gap;

  @override
  _SnapPhysics applyTo(ScrollPhysics? ancestor) =>
      _SnapPhysics(gap, parent: buildParent(ancestor));

  @override
  bool get allowImplicitScrolling => false;

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    final from = position.pixels;
    final free = FrictionSimulation(.135, from, velocity).finalX;
    final to = ((free / gap).round() * gap).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    final tolerance = toleranceFor(position);
    if ((to - from).abs() < tolerance.distance) return null;
    // Sekin yoki teskari tomonga: yaqin chiziqqa tortiladi
    if (velocity.abs() < 200 || (to - from).sign != velocity.sign) {
      return ScrollSpringSimulation(
        spring,
        from,
        to,
        velocity,
        tolerance: tolerance,
      );
    }
    return FrictionSimulation.through(
      from,
      to,
      velocity,
      tolerance.velocity * velocity.sign,
    );
  }
}

class _RulerPainter extends CustomPainter {
  _RulerPainter({
    required this.scroll,
    required this.axis,
    required this.gap,
    required this.last,
    required this.major,
    required this.label,
    required this.ink,
    required this.accent,
    required this.style,
    required this.scaler,
  }) : super(repaint: scroll);

  final ScrollController scroll;
  final Axis axis;
  final double gap;
  final int last, major;
  final String Function(int index) label;
  final Color ink, accent;
  final TextStyle style;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size size) {
    if (!scroll.hasClients || !scroll.position.hasPixels) return;
    canvas.clipRect(Offset.zero & size);
    final horizontal = axis == Axis.horizontal;
    final view = horizontal ? size.width : size.height;
    // Chiziqlar shu chetdan boshlanadi: yotiqda past, tikda o'ng
    final edge = horizontal ? size.height : size.width;
    Offset at(double along, double up) =>
        horizontal ? Offset(along, edge - up) : Offset(edge - up, along);

    final middle = view / 2;
    final offset = scroll.offset;
    final first = max(0, ((offset - middle) / gap).floor());
    final end = min(last, ((offset + middle) / gap).ceil());
    final long = horizontal ? 76.0 : 62.0;
    final paint = Paint()..strokeCap = StrokeCap.round;
    for (var i = first; i <= end; i++) {
      final along = middle + i * gap - offset;
      final isMajor = i % major == 0;
      final isHalf = i % major == major ~/ 2 && major.isEven;
      paint
        ..strokeWidth = isMajor ? 2.5 : 1.5
        ..color = ink.withValues(alpha: isMajor ? .9 : .45);
      canvas.drawLine(
        at(along, 1),
        at(along, isMajor ? long : (isHalf ? long * .7 : long * .45)),
        paint,
      );
      // Ko'rsatkich ostidagi son o'chib turadi: u tepada katta yozilgan
      final near = ((along - middle).abs() / 24 - .5).clamp(0.0, 1.0);
      if (!isMajor || near == 0) continue;
      final text = TextPainter(
        text: TextSpan(
          text: label(i),
          style: style.copyWith(color: ink.withValues(alpha: near)),
        ),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      final center = at(
        along,
        long + 10 + (horizontal ? text.height : text.width) / 2,
      );
      text
        ..paint(canvas, center - Offset(text.width / 2, text.height / 2))
        ..dispose();
    }
    canvas.drawLine(
      at(middle, 2),
      at(middle, horizontal ? edge - 2 : edge * .5),
      Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3.5
        ..color = accent,
    );
  }

  @override
  bool shouldRepaint(_RulerPainter old) =>
      ink != old.ink || accent != old.accent || scaler != old.scaler;
}
