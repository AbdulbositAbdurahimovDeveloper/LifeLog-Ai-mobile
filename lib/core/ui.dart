import 'dart:math';

import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoActivityIndicator, CupertinoSliverRefreshControl;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../app/icons.dart';
import '../app/platform.dart';
import '../app/theme.dart';
import 'api_error.dart';
import 'data.dart';
import 'glass.dart';
import 'widgets.dart';

extension UiContext on BuildContext {
  TextStyle get muted => text.bodyMedium!.copyWith(color: colors.inkMuted);

  void toast(String message) => ScaffoldMessenger.of(this)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Amalni bajaradi, xato bo'lsa pastda ko'rsatadi. Muvaffaqiyatda `true`.
Future<bool> runSafely(
  BuildContext context,
  Future<void> Function() action,
) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await action();
    return true;
  } catch (e) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(errorMessage(e))));
    return false;
  }
}

/// Pastki varaq. Klaviatura ochilganda forma uning ustida qoladi.
Future<T?> showSheet<T>(
  BuildContext context, {
  required String title,
  required Widget child,
}) {
  Widget body(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 14,
    children: [
      Semantics(
        header: true,
        child: Text(title, style: context.text.titleLarge),
      ),
      child,
    ],
  );

  // Paket varag'i va dialogi ham qatlamli: Android'da oddiysi silliqroq
  if (liquidGlass && !lightGlass) return showGlassSheet<T>(context, body);
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => Padding(
      // Klaviatura yoki telefonning pastki tugmalari: qaysi biri ochiq bo'lsa
      padding: EdgeInsets.only(
        bottom:
            MediaQuery.viewInsetsOf(context).bottom +
            MediaQuery.paddingOf(context).bottom,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: body(context),
      ),
    ),
  );
}

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  bool danger = false,
}) async {
  if (liquidGlass && !lightGlass) {
    return showGlassConfirm(
      context,
      title: title,
      message: message,
      action: action,
      danger: danger,
    );
  }
  return await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(message),
          shape: lightGlass ? tileShape : null,
          actionsPadding: lightGlass
              ? const EdgeInsets.fromLTRB(20, 0, 20, 20)
              : null,
          actions: lightGlass
              ? [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 8,
                    children: [
                      FilledButton(
                        onPressed: () => Navigator.pop(context, true),
                        style: danger
                            ? FilledButton.styleFrom(
                                backgroundColor: context.colors.danger,
                                foregroundColor: context.colors.bg,
                              )
                            : null,
                        child: Text(action),
                      ),
                      OutlinedButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Bekor qilish'),
                      ),
                    ],
                  ),
                ]
              : [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Bekor qilish'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context, true),
                    style: danger
                        ? TextButton.styleFrom(
                            foregroundColor: context.colors.danger,
                          )
                        : null,
                    child: Text(action),
                  ),
                ],
        ),
      ) ??
      false;
}

/// Ekran qolipi: fon, sarlavha, o'rtada cheklangan kenglik, ixtiyoriy
/// tortib yangilash. [bottom] pastda qotib turadi (bosh barmoq yetadigan joy).
class AppPage extends StatelessWidget {
  const AppPage({
    super.key,
    this.title,
    this.subtitle,
    this.eyebrow,
    this.actions = const [],
    required this.children,
    this.onRefresh,
    this.bottom,
    this.controller,
  });

  final String? title;
  final String? subtitle;
  final String? eyebrow;
  final List<Widget> actions;
  final List<Widget> children;
  final Future<void> Function()? onRefresh;
  final Widget? bottom;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.canPop(context);
    final content = [
      if (title != null || canPop) _header(context, canPop),
      ...children,
    ];
    if (liquidGlass) {
      return _GlassPage(
        title: title,
        canPop: canPop,
        onRefresh: onRefresh,
        bottom: bottom,
        controller: controller,
        children: content,
      );
    }
    Widget list = ListView(
      controller: controller,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        16,
        8,
        16,
        24 + (bottom == null ? MediaQuery.paddingOf(context).bottom : 0),
      ),
      children: [...content],
    );
    if (onRefresh != null) {
      list = RefreshIndicator(
        onRefresh: onRefresh!,
        color: AppColors.onAccent,
        backgroundColor: AppColors.accent,
        child: list,
      );
    }
    return AppBackground(
      child: SafeArea(
        bottom: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              children: [
                Expanded(child: list),
                if (bottom != null)
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                      child: bottom,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context, bool canPop) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (canPop && !liquidGlass)
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: IconButton(
              tooltip: 'Orqaga',
              onPressed: () => Navigator.maybePop(context),
              icon: Icon(AppIcons.arrowBack),
            ),
          ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              if (eyebrow != null)
                Text(
                  eyebrow!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.muted,
                ),
              if (title != null)
                Semantics(
                  header: true,
                  child: Text(
                    title!,
                    style: canPop && !liquidGlass
                        ? context.text.titleLarge
                        : context.text.headlineLarge,
                  ),
                ),
              if (subtitle != null) Text(subtitle!, style: context.muted),
            ],
          ),
        ),
        ...actions,
      ],
    ),
  );
}

/// Shisha sahifa: kontent shisha panel ostidan o'tadi, tortib yangilash
/// Apple uslubida.
class _GlassPage extends StatefulWidget {
  const _GlassPage({
    required this.title,
    required this.canPop,
    required this.onRefresh,
    required this.bottom,
    required this.controller,
    required this.children,
  });

  final String? title;
  final bool canPop;
  final Future<void> Function()? onRefresh;
  final Widget? bottom;
  final ScrollController? controller;
  final List<Widget> children;

  @override
  State<_GlassPage> createState() => _GlassPageState();
}

class _GlassPageState extends State<_GlassPage> {
  final _offset = ValueNotifier<double>(0);

  @override
  void dispose() {
    _offset.dispose();
    super.dispose();
  }

  bool _scrolled(ScrollNotification n) {
    if (n.depth == 0 && n.metrics.axis == Axis.vertical) {
      _offset.value = n.metrics.pixels;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final bottom = widget.bottom;
    final side = max(16.0, (MediaQuery.sizeOf(context).width - 640) / 2 + 16);
    return AppBackground(
      child: Stack(
        children: [
          Column(
            children: [
              Expanded(
                child: NotificationListener<ScrollNotification>(
                  onNotification: _scrolled,
                  child: CustomScrollView(
                    controller: widget.controller,
                    physics: const AlwaysScrollableScrollPhysics(
                      parent: BouncingScrollPhysics(),
                    ),
                    slivers: [
                      if (widget.onRefresh != null)
                        CupertinoSliverRefreshControl(
                          onRefresh: widget.onRefresh,
                          // Aylana kamera o'yig'i ostida qolmasin
                          builder: (context, mode, pulled, trigger, extent) =>
                              Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Positioned(
                                    top: padding.top,
                                    left: 0,
                                    right: 0,
                                    height: pulled,
                                    child: Center(
                                      child: Opacity(
                                        opacity: (pulled / trigger).clamp(0, 1),
                                        child: const CupertinoActivityIndicator(
                                          radius: 14,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                        ),
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(
                          side,
                          padding.top +
                              (widget.canPop ? GlassPageBar.height : 0) +
                              8,
                          side,
                          24 + (bottom == null ? padding.bottom : 0),
                        ),
                        sliver: SliverList.list(children: widget.children),
                      ),
                    ],
                  ),
                ),
              ),
              if (bottom != null)
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(side, 8, side, 12),
                    child: bottom,
                  ),
                ),
            ],
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: GlassPageBar(
              offset: _offset,
              title: widget.title,
              canPop: widget.canPop,
            ),
          ),
        ],
      ),
    );
  }
}

/// Server ma'lumoti: yuklanishda skelet, xatoda sabab va "Qayta urinish".
/// Yangilashda xato bo'lsa eski ma'lumot ekranda qoladi.
class Loaded<T> extends ConsumerWidget {
  const Loaded({
    super.key,
    required this.value,
    required this.builder,
    this.skeleton = 200,
  });

  final AsyncValue<T> value;
  final Widget Function(T data) builder;
  final double skeleton;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = value.value;
    final error = value.isLoading ? null : value.error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        if (error != null)
          GlassCard(
            child: Column(
              spacing: 12,
              children: [
                ErrorText(errorMessage(error)),
                OutlinedButton(
                  onPressed: () => ref.read(revisionProvider.notifier).bump(),
                  child: const Text('Qayta urinish'),
                ),
              ],
            ),
          ),
        if (data != null)
          builder(data)
        else if (error == null)
          Semantics(
            label: 'Yuklanmoqda',
            child: GlassCard(
              child: SizedBox(
                height: skeleton,
                child: const Center(
                  child: CircularProgressIndicator.adaptive(),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Sarlavhali kartochka, o'ng tomonda ixtiyoriy amal.
class Section extends StatelessWidget {
  const Section({super.key, this.title, this.action, required this.children});

  final String? title;
  final Widget? action;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => GlassCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        if (title != null || action != null)
          // Katta shriftda amal sig'masa keyingi qatorga tushadi
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Semantics(
                header: true,
                child: Text(title ?? '', style: context.text.titleMedium),
              ),
              ?action,
            ],
          ),
        ...children,
      ],
    ),
  );
}

/// Qator va kunlar burchagi: shisha ko'rinishda Apple'niki kabi silliq egri.
ShapeBorder get tileShape => liquidGlass
    ? RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(20))
    : RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));

/// Bosiladigan qator: sarlavha, izoh, o'ngda qiymat.
class RowTile extends StatelessWidget {
  const RowTile({
    super.key,
    required this.title,
    this.subtitle,
    this.value,
    this.leading,
    this.onTap,
    this.chevron,
  });

  final String title;
  final String? subtitle;
  final String? value;
  final Widget? leading;
  final VoidCallback? onTap;
  final bool? chevron;

  @override
  Widget build(BuildContext context) => Material(
    color: context.colors.tile,
    shape: tileShape,
    child: InkWell(
      customBorder: tileShape,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: MergeSemantics(
            child: Row(
              spacing: 12,
              children: [
                ?leading,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(title, style: context.text.titleMedium),
                      if (subtitle != null)
                        Text(subtitle!, style: context.muted),
                    ],
                  ),
                ),
                if (value != null)
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.sizeOf(context).width * .34,
                    ),
                    child: Text(
                      value!,
                      textAlign: TextAlign.end,
                      style: context.text.titleMedium,
                    ),
                  ),
                if (chevron ?? onTap != null)
                  Icon(AppIcons.chevronRight, color: context.colors.inkMuted),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Yoqib-o'chiriladigan qator.
class SwitchRow extends StatelessWidget {
  const SwitchRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title, subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => liquidGlass
      ? Row(
          spacing: 12,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(title, style: context.text.titleMedium),
                  Text(subtitle, style: context.muted),
                ],
              ),
            ),
            GlassToggleSwitch(value: value, onChanged: onChanged, label: title),
          ],
        )
      : SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(title),
          subtitle: Text(subtitle),
          value: value,
          onChanged: onChanged,
        );
}

/// Bittasi tanlanadigan maydon: bosilsa ro'yxat pastki varaqda ochiladi.
class Select<T extends Object> extends StatelessWidget {
  const Select({
    super.key,
    this.label,
    this.title,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final String? label;

  /// Varaqning sarlavhasi, [label] bo'lmasa.
  final String? title;
  final Map<T, String> options;
  final T? value;
  final ValueChanged<T>? onChanged;

  Future<void> _open(BuildContext context) async {
    // Klaviatura varaqni surib qo'ymasin, yopilgach ham qaytib chiqmasin
    FocusManager.instance.primaryFocus?.unfocus();
    final next = await showSheet<T>(
      context,
      title: label ?? title ?? 'Tanlang',
      child: Builder(
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            for (final MapEntry(:key, value: name) in options.entries)
              Semantics(
                selected: key == value,
                child: RowTile(
                  title: name,
                  chevron: false,
                  leading: Icon(
                    key == value
                        ? AppIcons.radioButtonChecked
                        : AppIcons.radioButtonOff,
                    color: key == value
                        ? context.colors.link
                        : context.colors.inkMuted,
                  ),
                  onTap: () => Navigator.pop(context, key),
                ),
              ),
          ],
        ),
      ),
    );
    if (next == null || next == value || !context.mounted) return;
    HapticFeedback.selectionClick();
    onChanged?.call(next);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = options[value];
    final enabled = onChanged != null;
    final field = Semantics(
      button: true,
      enabled: enabled,
      label: label ?? title,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: enabled ? () => _open(context) : null,
        child: InputDecorator(
          decoration: InputDecoration(enabled: enabled),
          child: Row(
            spacing: 8,
            children: [
              Expanded(
                child: Text(
                  text ?? 'Tanlang',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodyLarge!.copyWith(
                    color: text == null || !enabled ? c.inkMuted : c.ink,
                  ),
                ),
              ),
              Icon(AppIcons.expandMore, size: 18, color: c.inkMuted),
            ],
          ),
        ),
      ),
    );
    if (label == null) return field;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          // Nomi maydonning o'zida o'qiladi
          child: ExcludeSemantics(child: Text(label!, style: context.muted)),
        ),
        field,
      ],
    );
  }
}

/// Son maydoni yonida "−" va "+": klaviaturasiz ham o'zgartirsa bo'ladi.
class NumberStepper extends StatelessWidget {
  const NumberStepper({
    super.key,
    required this.label,
    required this.controller,
    required this.step,
    this.min = 0,
    this.max = 100000,
    this.start = 0,
    this.suffix,
    this.error,
    this.onChanged,
  });

  final String label;
  final TextEditingController controller;
  final double step, min, max;

  /// Maydon bo'sh turganda "+" bosilsa boshlanadigan qiymat.
  final double start;
  final String? suffix;
  final String? error;
  final VoidCallback? onChanged;

  void _move(double delta) {
    final current = double.tryParse(controller.text.replaceAll(',', '.'));
    final next = (current == null ? start : current + delta).clamp(min, max);
    var text = next.toStringAsFixed(1).replaceAll('.', ',');
    if (text.endsWith(',0')) text = text.substring(0, text.length - 2);
    controller.text = text;
    HapticFeedback.selectionClick();
    onChanged?.call();
  }

  static ButtonStyle? _stepStyle(BuildContext context) => liquidGlass
      ? IconButton.styleFrom(
          backgroundColor: context.colors.tile,
          foregroundColor: context.colors.ink,
          fixedSize: const Size.square(48),
        )
      : null;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 6,
    children: [
      Text(label, style: context.muted),
      Row(
        spacing: 8,
        children: [
          IconButton.filledTonal(
            style: _stepStyle(context),
            tooltip: '$label: kamaytirish',
            onPressed: () => _move(-step),
            icon: Icon(AppIcons.remove),
          ),
          Expanded(
            child: TextField(
              key: ValueKey(label),
              controller: controller,
              textAlign: TextAlign.center,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                LengthLimitingTextInputFormatter(6),
              ],
              style: context.text.titleLarge,
              decoration: InputDecoration(suffixText: suffix),
              onChanged: (_) => onChanged?.call(),
            ),
          ),
          IconButton.filledTonal(
            style: _stepStyle(context),
            tooltip: "$label: ko'paytirish",
            onPressed: () => _move(step),
            icon: Icon(AppIcons.add),
          ),
        ],
      ),
      if (error != null) ErrorText(error!),
    ],
  );
}

/// Bosilganda server so'rovi ketadigan tugma: tugaguncha aylana, qayta bosilmaydi.
class ActionButton extends StatefulWidget {
  const ActionButton({
    super.key,
    required this.label,
    required this.action,
    this.secondary = false,
    this.danger = false,
  });

  final String label;
  final Future<void> Function()? action;
  final bool secondary;
  final bool danger;

  @override
  State<ActionButton> createState() => _ActionButtonState();
}

class _ActionButtonState extends State<ActionButton> {
  bool _busy = false;

  Future<void> _press() async {
    setState(() => _busy = true);
    await runSafely(context, widget.action!);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final onPressed = _busy || widget.action == null ? null : _press;
    if (!widget.secondary && !widget.danger) {
      return PrimaryButton(
        label: widget.label,
        busy: _busy,
        onPressed: widget.action == null ? null : _press,
      );
    }
    return OutlinedButton(
      onPressed: onPressed,
      style: widget.danger
          ? OutlinedButton.styleFrom(foregroundColor: context.colors.danger)
          : null,
      child: _busy
          ? SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                semanticsLabel: widget.label,
              ),
            )
          : Text(widget.label),
    );
  }
}
