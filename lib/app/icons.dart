import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';

import 'platform.dart';

/// Ikonkalar: Material va shisha ko'rinish uchun Apple uslubidagi juftlari.
/// Nomlari [Icons] dagi bilan bir xil.
abstract final class AppIcons {
  static IconData _pick(IconData material, IconData apple) =>
      liquidGlass ? apple : material;

  static IconData get arrowBack => _pick(Icons.arrow_back, CupertinoIcons.back);
  static IconData get chevronLeft =>
      _pick(Icons.chevron_left, CupertinoIcons.chevron_back);
  static IconData get expandMore =>
      _pick(Icons.expand_more, CupertinoIcons.chevron_down);
  static IconData get chevronRight =>
      _pick(Icons.chevron_right, CupertinoIcons.chevron_forward);
  static IconData get add => _pick(Icons.add, CupertinoIcons.add);
  static IconData get remove => _pick(Icons.remove, CupertinoIcons.minus);
  static IconData get close => _pick(Icons.close, CupertinoIcons.xmark);
  static IconData get todayOutlined =>
      _pick(Icons.today_outlined, CupertinoIcons.calendar);
  static IconData get today =>
      _pick(Icons.today, CupertinoIcons.calendar_today);
  static IconData get barChartOutlined =>
      _pick(Icons.bar_chart_outlined, CupertinoIcons.chart_bar);
  static IconData get barChart =>
      _pick(Icons.bar_chart, CupertinoIcons.chart_bar_fill);
  static IconData get monitorWeightOutlined =>
      _pick(Icons.monitor_weight_outlined, CupertinoIcons.gauge);
  static IconData get monitorWeight =>
      _pick(Icons.monitor_weight, CupertinoIcons.gauge);
  static IconData get personOutline =>
      _pick(Icons.person_outline, CupertinoIcons.person);
  static IconData get person => _pick(Icons.person, CupertinoIcons.person_fill);
  static IconData get peopleOutline =>
      _pick(Icons.people_outline, CupertinoIcons.person_2);
  static IconData get memory => _pick(Icons.memory, CupertinoIcons.sparkles);
  static IconData get notifications =>
      _pick(Icons.notifications_outlined, CupertinoIcons.bell);
  static IconData get alarm => _pick(Icons.alarm, CupertinoIcons.alarm);
  // Apple to'plamida karnay belgisi yo'q
  static IconData get campaign => Icons.campaign_outlined;
  static IconData get history => _pick(Icons.history, CupertinoIcons.clock);
  static IconData get search => _pick(Icons.search, CupertinoIcons.search);
  static IconData get photoCameraOutlined =>
      _pick(Icons.photo_camera_outlined, CupertinoIcons.camera);
  static IconData get photoLibraryOutlined =>
      _pick(Icons.photo_library_outlined, CupertinoIcons.photo_on_rectangle);
  static IconData get editOutlined =>
      _pick(Icons.edit_outlined, CupertinoIcons.pencil);
  static IconData get addPhotoAlternateOutlined =>
      _pick(Icons.add_photo_alternate_outlined, CupertinoIcons.photo);
  static IconData get imageNotSupportedOutlined =>
      _pick(Icons.image_not_supported_outlined, CupertinoIcons.photo);
  static IconData get brokenImageOutlined =>
      _pick(Icons.broken_image_outlined, CupertinoIcons.photo);
  static IconData get deleteOutline =>
      _pick(Icons.delete_outline, CupertinoIcons.trash);
  static IconData get visibilityOutlined =>
      _pick(Icons.visibility_outlined, CupertinoIcons.eye);
  static IconData get visibilityOffOutlined =>
      _pick(Icons.visibility_off_outlined, CupertinoIcons.eye_slash);
  static IconData get flashAuto =>
      _pick(Icons.flash_auto, CupertinoIcons.bolt_fill);
  static IconData get flashOff =>
      _pick(Icons.flash_off, CupertinoIcons.bolt_slash_fill);
  static IconData get send =>
      _pick(Icons.send, CupertinoIcons.arrow_up_circle_fill);
  static IconData get openInNew =>
      _pick(Icons.open_in_new, CupertinoIcons.arrow_up_right_square);
  static IconData get systemUpdate =>
      _pick(Icons.system_update, CupertinoIcons.arrow_down_circle);
  static IconData get lockOutline =>
      _pick(Icons.lock_outline, CupertinoIcons.lock);
  static IconData get logout =>
      _pick(Icons.logout, CupertinoIcons.square_arrow_right);
  static IconData get adminPanelSettingsOutlined =>
      _pick(Icons.admin_panel_settings_outlined, CupertinoIcons.shield);
  static IconData get checkCircle =>
      _pick(Icons.check_circle, CupertinoIcons.checkmark_circle_fill);
  static IconData get circleOutlined =>
      _pick(Icons.circle_outlined, CupertinoIcons.circle);
  static IconData get radioButtonChecked =>
      _pick(Icons.radio_button_checked, CupertinoIcons.largecircle_fill_circle);
  static IconData get radioButtonOff =>
      _pick(Icons.radio_button_off, CupertinoIcons.circle);
}
