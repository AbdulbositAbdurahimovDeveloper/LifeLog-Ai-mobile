import 'dart:math';
import 'dart:ui';

import 'package:cupertino_ui/cupertino_ui.dart'
    show
        CupertinoDatePicker,
        CupertinoDatePickerMode,
        CupertinoTheme,
        CupertinoThemeData,
        CupertinoTextThemeData,
        // ignore: deprecated_member_use
        CupertinoUiCompatibilityBridge;
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart';

import '../app/icons.dart';
import '../app/platform.dart';
import '../app/theme.dart';

/// Liquid Glass qismlari. Faqat `liquidGlass` bo'lganda ishlatiladi.
///
/// Shisha faqat boshqaruv qatlamida turadi (panel, tugma, varaq, dialog).
/// Kartochkalar tekis: raqamlar o'qilsin va aylantirish silliq bo'lsin.

/// Shader'larni oldindan tayyorlaydi: birinchi ochilishda qotmasin.
Future<void> prepareGlass() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Android: kontent tizim panellari ostidan ham o'tadi
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  await LiquidGlassWidgets.initialize();
}

/// Android'da xiralashtirish o'rniga quyuqroq rang: orqadagi matn yozuvga
/// xalaqit bermasin.
const _lightOpacity = .97;

/// Ilova ildizi. iPhone'da to'liq shisha, qiynalsa sifati o'zi pasayadi.
/// Android'da panel, tugma va varaqlarni o'zimiz chizamiz, paketdan faqat
/// kalit qoladi: shadersiz va sifat o'lchagichsiz.
Widget glassRoot(Widget app) => LiquidGlassWidgets.wrap(
  theme: lightGlass ? GlassThemeData.minimal() : const GlassThemeData.ios27(),
  adaptiveQuality: !lightGlass,
  brightnessResolver: Theme.maybeBrightnessOf,
  child: app,
);

/// `MaterialApp.builder`: paket hali eski `flutter/cupertino` dan foydalanadi.
/// Ko'prik hamma ikonkani yashil qilib qo'yadi, asl rangi qaytariladi.
Widget glassBridge(BuildContext context, Widget? child) =>
    // ignore: deprecated_member_use
    CupertinoUiCompatibilityBridge(
      child: IconTheme(data: Theme.of(context).iconTheme, child: child!),
    );

/// Android'ning pastdagi uchta tugmasi egallagan joy (48). iPhone va
/// Android'dagi ingichka chiziqda 0: unga yaqin tursa bo'ladi.
double _systemButtons(BuildContext context) {
  final inset = MediaQuery.viewPaddingOf(context).bottom;
  return inset > 40 ? inset : 0;
}

typedef GlassTabItem = ({Widget icon, Widget activeIcon, String label});

/// Suzuvchi pastki panel. [action] uning yonidagi alohida dumaloq tugma.
class GlassTabs extends StatelessWidget {
  const GlassTabs({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelect,
    this.action,
  });

  final List<GlassTabItem> items;
  final int selected;
  final ValueChanged<int> onSelect;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bg = Theme.of(context).scaffoldBackgroundColor;
    final inset = MediaQuery.viewPaddingOf(context).bottom;
    final buttons = _systemButtons(context);
    return Container(
      // Ro'yxat panel ortida keskin kesilmay, asta so'nadi
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            bg.withValues(alpha: 0),
            // Tizim tugmalari orqasidan matn ko'rinib turmasin
            bg.withValues(alpha: buttons > 0 ? 1 : .85),
          ],
          stops: buttons > 0 ? const [0, .6] : null,
        ),
      ),
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        // Pastdagi ingichka chiziq panelga tegmasin
        buttons > 0 ? buttons : (inset > 0 ? 14 : 4),
      ),
      child: Row(
        children: [
          Expanded(
            // Panel balandligi qotib turadi: yozuv undan toshib ketmasin
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.2,
              child: lightGlass
                  ? _LightTabBar(
                      items: items,
                      selected: selected,
                      onSelect: onSelect,
                    )
                  : GlassTabBar.bottom(
                      horizontalPadding: 0,
                      verticalPadding: 8,
                      selectedIndex: selected,
                      onTabSelected: onSelect,
                      selectedIconColor: c.link,
                      selectedLabelColor: c.link,
                      unselectedIconColor: c.ink,
                      unselectedLabelColor: c.ink,
                      textStyle: const TextStyle(fontFamily: 'Inter'),
                      tabs: [
                        for (final item in items)
                          GlassTab(
                            icon: item.icon,
                            activeIcon: item.activeIcon,
                            label: item.label,
                          ),
                      ],
                    ),
            ),
          ),
          if (action != null) ...[const SizedBox(width: 8), action!],
        ],
      ),
    );
  }
}

/// Dumaloq shisha tugma. [prominent]: yashil, asosiy amal.
class GlassCircleButton extends StatelessWidget {
  const GlassCircleButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.size = 44,
    this.color,
    this.prominent = false,
    this.iconAngle = 0,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final double size;
  final Color? color;
  final bool prominent;

  /// Faqat ikonka buriladi: shishaning yorug'ligi joyida qoladi.
  final double iconAngle;

  @override
  Widget build(BuildContext context) {
    final icon = Transform.rotate(
      angle: iconAngle,
      child: Icon(
        this.icon,
        size: size * .48,
        color: prominent ? AppColors.onAccent : color ?? context.colors.ink,
      ),
    );
    if (lightGlass) {
      return _LightCircle(
        label: label,
        size: size,
        color: prominent ? AppColors.accent : null,
        onPressed: onPressed,
        child: icon,
      );
    }
    return GlassButton.custom(
      label: label,
      onTap: onPressed,
      width: size,
      height: size,
      shape: const LiquidOval(),
      useOwnLayer: true,
      style: prominent ? GlassButtonStyle.prominent : GlassButtonStyle.filled,
      tintColor: prominent ? AppColors.accent : null,
      child: icon,
    );
  }
}

/// Yengil shishaning sirti: xira fon o'rniga deyarli shaffof bo'lmagan rang,
/// tepasidan tushgan yorug'lik va yupqa hoshiya. Bitta shakl, qatlamsiz.
Decoration _lightSurface(BuildContext context, {Color? color}) {
  final c = context.colors;
  final dark = Theme.of(context).brightness == Brightness.dark;
  final base = color ?? Color.alphaBlend(c.card, c.bg);
  final shine = Colors.white.withValues(alpha: dark && color == null ? .1 : .3);
  return ShapeDecoration(
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color.alphaBlend(shine, base).withValues(alpha: _lightOpacity),
        base.withValues(alpha: _lightOpacity),
      ],
    ),
    shape: StadiumBorder(side: BorderSide(color: dark ? c.border : c.hairline)),
  );
}

/// Android'dagi pastki panel. Paketniki har kadrda bir necha qatlam chizadi:
/// zaif grafikada butun ekrandan ham uch baravar qimmat edi.
class _LightTabBar extends StatelessWidget {
  const _LightTabBar({
    required this.items,
    required this.selected,
    required this.onSelect,
  });

  final List<GlassTabItem> items;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      height: 62,
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(4),
      decoration: _lightSurface(context),
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedAlign(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 320),
            curve: Curves.easeOutBack,
            alignment: Alignment(-1 + 2 * selected / (items.length - 1), 0),
            child: FractionallySizedBox(
              widthFactor: 1 / items.length,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  color: c.hairline,
                  shape: const StadiumBorder(),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final (i, item) in items.indexed)
                Expanded(child: _tab(context, i, item)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _tab(BuildContext context, int index, GlassTabItem item) {
    final active = index == selected;
    final color = active ? context.colors.link : context.colors.ink;
    return Semantics(
      button: true,
      selected: active,
      inMutuallyExclusiveGroup: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onSelect(index),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconTheme.merge(
              data: IconThemeData(color: color, size: 24),
              child: active ? item.activeIcon : item.icon,
            ),
            const SizedBox(height: 2),
            Text(
              item.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 11,
                height: 1.2,
                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Android'dagi dumaloq tugma: bosilganda sal kattalashadi.
class _LightCircle extends StatefulWidget {
  const _LightCircle({
    required this.label,
    required this.size,
    required this.color,
    required this.onPressed,
    required this.child,
  });

  final String label;
  final double size;
  final Color? color;
  final VoidCallback onPressed;
  final Widget child;

  @override
  State<_LightCircle> createState() => _LightCircleState();
}

class _LightCircleState extends State<_LightCircle> {
  bool _down = false;

  void _press(bool down) => setState(() => _down = down);

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: widget.label,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onPressed,
      onTapDown: (_) => _press(true),
      onTapUp: (_) => _press(false),
      onTapCancel: () => _press(false),
      child: AnimatedScale(
        scale: _down ? 1.08 : 1,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOut,
        child: Container(
          width: widget.size,
          height: widget.size,
          alignment: Alignment.center,
          decoration: _lightSurface(context, color: widget.color),
          child: widget.child,
        ),
      ),
    ),
  );
}

typedef GlassFanItem = ({IconData icon, String label, VoidCallback onPressed});

/// Yashil "+" tugma. Bosilganda "×" ga aylanadi va [items] uning ichidan
/// yoy bo'ylab aylanib chiqadi: birinchisi chapda, oxirgisi tepada.
/// [above] ochilgan tugmalar ustida ko'rinadi, `close` menyuni yopadi.
class GlassFanButton extends StatefulWidget {
  const GlassFanButton({
    super.key,
    required this.icon,
    required this.label,
    required this.items,
    this.above,
    this.size = 62,
  });

  final IconData icon;
  final String label;
  final List<GlassFanItem> items;
  final Widget Function(BuildContext context, VoidCallback close)? above;
  final double size;

  @override
  State<GlassFanButton> createState() => _GlassFanButtonState();
}

class _GlassFanButtonState extends State<GlassFanButton> {
  bool _hidden = false;

  void _show() {
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
    HapticFeedback.lightImpact();
    final navigator = Navigator.of(context);
    final screen = navigator.context.findRenderObject()! as RenderBox;
    final box = context.findRenderObject()! as RenderBox;
    final center = box.localToGlobal(
      box.size.center(Offset.zero),
      ancestor: screen,
    );
    final still = MediaQuery.disableAnimationsOf(context);
    final route = PageRouteBuilder<void>(
      opaque: false,
      barrierDismissible: true,
      barrierLabel: 'Yopish',
      barrierColor: Colors.black.withValues(alpha: .5),
      transitionDuration: Duration(milliseconds: still ? 0 : 520),
      reverseTransitionDuration: Duration(milliseconds: still ? 0 : 280),
      pageBuilder: (_, animation, _) => _GlassFan(
        button: widget,
        animation: animation,
        // Ekran burilsa ham tugma o'ng pastki burchakda qoladi
        inset: Offset(
          screen.size.width - center.dx,
          screen.size.height - center.dy,
        ),
      ),
    );
    navigator.push(route);
    // Menyu o'z tugmasini chizadi, ostidagisi shishadan ko'rinib turmasin.
    // Boshida va oxirida ikkalasi ham turadi: almashganda miltillamaydi.
    final animation = route.animation!;
    animation.addListener(() {
      final hidden = animation.value > .12;
      if (mounted && hidden != _hidden) setState(() => _hidden = hidden);
    });
  }

  @override
  Widget build(BuildContext context) => Visibility(
    visible: !_hidden,
    maintainSize: true,
    maintainAnimation: true,
    maintainState: true,
    child: GlassCircleButton(
      icon: widget.icon,
      label: widget.label,
      size: widget.size,
      prominent: true,
      onPressed: _show,
    ),
  );
}

class _GlassFan extends StatefulWidget {
  const _GlassFan({
    required this.button,
    required this.animation,
    required this.inset,
  });

  final GlassFanButton button;
  final Animation<double> animation;

  /// "+" markazidan ekranning o'ng va pastki chetigacha.
  final Offset inset;

  @override
  State<_GlassFan> createState() => _GlassFanState();
}

class _GlassFanState extends State<_GlassFan> {
  static const _radius = 205.0;
  static const _size = 64.0;
  static const _cell = 110.0;
  static const _labelHeight = 34.0;

  int? _picked;

  void _close([VoidCallback? then]) {
    // Yopilayotganda ikkinchi bosish ostidagi sahifani yopib yubormasin
    if (!(ModalRoute.of(context)?.isCurrent ?? false)) return;
    Navigator.pop(context);
    then?.call();
  }

  void _pick(int index) {
    if (_picked != null) return;
    setState(() => _picked = index);
    HapticFeedback.selectionClick();
    _close(widget.button.items[index].onPressed);
  }

  static Curve _turn(bool closing) =>
      closing ? Curves.easeInOutCubic : Curves.easeOutCubic;

  /// [index]-tugmaning yo'li: "+" ichidan spiral bo'ylab o'z joyigacha.
  Widget _item(int index, double value, bool closing) {
    final items = widget.button.items;
    final item = items[index];
    final last = max(items.length - 1, 1);
    // Tepadagisi birinchi chiqadi, qolgani ketidan
    final start = .22 * (items.length - 1 - index) / last;
    final picked = _picked == index;
    // Tanlangani joyida qolib, shishadek tarqaladi
    final t = picked ? 1.0 : Interval(start, start + .78).transform(value);
    final out = closing
        ? Curves.easeInOutCubic.transform(t)
        : Curves.easeOutBack.transform(t);
    final turn = 1 - _turn(closing).transform(t);
    // 148° (chapda) dan 90° (tepada) gacha. Hammasi pastki panel tomondan
    // boshlab yelpig'ichdek ochiladi.
    final end = 148 - 58 * index / last;
    final angle = (end + (205 - end) * turn) * pi / 180;
    final center = Offset(cos(angle), -sin(angle)) * (_radius * out);
    final leaving = picked ? widget.animation : kAlwaysCompleteAnimation;
    final circle = Transform.scale(
      scale: .35 + .65 * out,
      child: GlassCircleButton(
        icon: item.icon,
        label: item.label,
        size: _size,
        iconAngle: -1.5 * pi * turn,
        onPressed: () => _pick(index),
      ),
    );
    return Positioned(
      right: widget.inset.dx - center.dx - _cell / 2,
      bottom: widget.inset.dy - center.dy - _size / 2 - _labelHeight,
      width: _cell,
      height: _size + _labelHeight,
      child: Column(
        children: [
          if (lightGlass)
            FadeTransition(opacity: leaving, child: circle)
          else
            GlassMaterializeTransition(animation: leaving, child: circle),
          Expanded(
            child: Opacity(
              opacity: const Interval(.6, 1).transform(value),
              // Yozuvi ham tugmaning bir qismi, u ekran o'quvchiga takror
              child: ExcludeSemantics(
                child: GestureDetector(
                  onTap: () => _pick(index),
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: _FanLabel(item.label),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final button = widget.button;
    final above = button.above?.call(context, _close);
    // Yozuvlar qo'shni tugmaga kirib ketmasin
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: AnimatedBuilder(
        animation: widget.animation,
        child: above,
        builder: (context, above) {
          final value = widget.animation.value;
          final closing = widget.animation.status == AnimationStatus.reverse;
          return Stack(
            children: [
              if (above != null)
                Positioned(
                  left: 20,
                  right: 16,
                  top: MediaQuery.paddingOf(context).top + 16,
                  bottom: widget.inset.dy + _radius + _size / 2 + 20,
                  child: Align(
                    alignment: Alignment.bottomRight,
                    child: Opacity(
                      opacity: const Interval(.5, 1).transform(value),
                      child: Material(
                        type: MaterialType.transparency,
                        child: above,
                      ),
                    ),
                  ),
                ),
              for (var i = 0; i < button.items.length; i++)
                _item(i, value, closing),
              Positioned(
                right: widget.inset.dx - button.size / 2,
                bottom: widget.inset.dy - button.size / 2,
                child: GlassCircleButton(
                  icon: button.icon,
                  label: 'Yopish',
                  size: button.size,
                  prominent: true,
                  // "+" 135° buriladi va "×" bo'lib to'xtaydi
                  iconAngle: .75 * pi * _turn(closing).transform(value),
                  onPressed: _close,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Xira fon ustidagi kichik yozuv.
class _FanLabel extends StatelessWidget {
  const _FanLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: ShapeDecoration(
      color: Theme.of(context).scaffoldBackgroundColor,
      shape: const StadiumBorder(),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      child: Text(
        text,
        maxLines: 1,
        style: context.text.labelMedium!.copyWith(
          color: context.colors.ink,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
  );
}

/// Sahifa tepasi: aylantirilganda xiralashgan panel va kichik sarlavha
/// chiqadi, orqaga tugmasi doim shishada turadi.
class GlassPageBar extends StatelessWidget {
  const GlassPageBar({
    super.key,
    required this.offset,
    required this.title,
    required this.canPop,
  });

  static const height = 44.0;

  final ValueNotifier<double> offset;
  final String? title;
  final bool canPop;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final top = MediaQuery.paddingOf(context).top;
    // Orqaga tugmasi bor sahifada sarlavha paneldan pastroqda boshlanadi
    final start = canPop ? 4.0 : 20.0;
    return SizedBox(
      height: top + height,
      child: Stack(
        children: [
          ValueListenableBuilder<double>(
            valueListenable: offset,
            builder: (context, value, title) {
              final t = ((value - start) / 24).clamp(0.0, 1.0);
              // Tepada turganda blur umuman chizilmaydi
              if (t == 0) return const SizedBox.shrink();
              final bar = DecoratedBox(
                decoration: BoxDecoration(
                  color: Theme.of(context).scaffoldBackgroundColor.withValues(
                    alpha: (lightGlass ? _lightOpacity : .45) * t,
                  ),
                  border: Border(
                    bottom: BorderSide(
                      width: 0,
                      color: c.hairline.withValues(alpha: c.hairline.a * t),
                    ),
                  ),
                ),
                child: Opacity(opacity: t, child: title),
              );
              if (lightGlass) return bar;
              return ClipRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 18 * t, sigmaY: 18 * t),
                  child: bar,
                ),
              );
            },
            child: Padding(
              padding: EdgeInsets.fromLTRB(64, top, 64, 0),
              child: Center(
                // Katta sarlavhaning o'zi o'qiladi, bu uning nusxasi
                child: ExcludeSemantics(
                  child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.3,
                    child: Text(
                      title ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.titleMedium,
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (canPop)
            Positioned(
              left: 16,
              top: top,
              child: GlassCircleButton(
                icon: AppIcons.arrowBack,
                label: 'Orqaga',
                onPressed: () => Navigator.maybePop(context),
              ),
            ),
        ],
      ),
    );
  }
}

/// Shisha varaq: balandligi ichidagiga qarab.
Future<T?> showGlassSheet<T>(BuildContext context, WidgetBuilder builder) =>
    GlassModalSheet.show<T>(
      context: context,
      detents: const {GlassSheetDetent.fitted},
      barrierLabel: 'Yopish',
      dragIndicatorSemanticLabel: 'Varaq',
      // Matn va maydonlar bosilganda butun varaq cho'zilmasin
      suppressInteractionOnChildren: true,
      builder: (context) {
        final scroll = ScrollControllerProvider.of(context);
        return Material(
          type: MaterialType.transparency,
          child: SingleChildScrollView(
            controller: scroll?.controller,
            physics: scroll?.physics,
            padding: EdgeInsets.fromLTRB(
              20,
              24,
              20,
              // Klaviatura ochiq bo'lsa u tizim tugmalarini ham qoplaydi
              20 +
                  max(
                    MediaQuery.viewInsetsOf(context).bottom,
                    _systemButtons(context),
                  ),
            ),
            child: builder(context),
          ),
        );
      },
    );

Future<bool> showGlassConfirm(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  required bool danger,
}) async =>
    await GlassDialog.show<bool>(
      context: context,
      title: title,
      message: message,
      barrierDismissible: true,
      actions: [
        GlassDialogAction(
          label: 'Bekor qilish',
          isCancel: true,
          onPressed: () => Navigator.pop(context, false),
        ),
        GlassDialogAction(
          label: action,
          isDestructive: danger,
          isPrimary: !danger,
          tintColor: danger ? null : AppColors.accent,
          foregroundColor: danger ? null : AppColors.onAccent,
          onPressed: () => Navigator.pop(context, true),
        ),
      ],
    ) ??
    false;

class GlassToggleSwitch extends StatelessWidget {
  const GlassToggleSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    required this.label,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final String label;

  @override
  Widget build(BuildContext context) => GlassSwitch(
    value: value,
    onChanged: onChanged,
    activeColor: AppColors.accent,
    semanticLabel: label,
  );
}

/// Aylanadigan soat.
class GlassTimeWheel extends StatelessWidget {
  const GlassTimeWheel({
    super.key,
    required this.initial,
    required this.onChanged,
  });

  final TimeOfDay initial;
  final ValueChanged<TimeOfDay> onChanged;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 200,
    child: CupertinoTheme(
      data: CupertinoThemeData(
        brightness: Theme.brightnessOf(context),
        textTheme: CupertinoTextThemeData(
          dateTimePickerTextStyle: context.text.titleLarge,
        ),
      ),
      child: CupertinoDatePicker(
        mode: CupertinoDatePickerMode.time,
        use24hFormat: true,
        initialDateTime: DateTime(2000, 1, 1, initial.hour, initial.minute),
        onDateTimeChanged: (t) => onChanged(TimeOfDay.fromDateTime(t)),
      ),
    ),
  );
}

/// Soat va batareya yozuvi fonga mos: mavzu tizimnikidan farq qilsa ham.
SystemUiOverlayStyle statusBarStyle(BuildContext context) {
  final dark = Theme.brightnessOf(context) == Brightness.dark;
  return (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
      .copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: dark
            ? Brightness.light
            : Brightness.dark,
        systemNavigationBarContrastEnforced: false,
      );
}
