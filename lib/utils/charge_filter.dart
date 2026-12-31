import 'package:PiliPlus/models/dynamics/result.dart';
import 'package:PiliPlus/utils/storage_pref.dart';

/// 充电专属内容过滤
///
/// 依据 B 站接口自身返回的结构化字段与角标判定，不按标题猜测：
/// - 视频详情/UP 主投稿: is_upower_exclusive、is_charging_arc、charging_pay
/// - 推荐/搜索/热门卡片: is_charge_video、badgepay、badge.text、badges
/// - 动态卡片: major.blocked.blocked_type == 3、
///   major.type == MAJOR_TYPE_UPOWER_COMMON、major.archive.badge.text == '充电专属'
abstract final class ChargeFilter {
  static bool hideChargeVideo = Pref.hideChargeVideo;
  static bool hideChargeDynamic = Pref.hideChargeDynamic;

  static const String chargeBadge = '充电专属';

  static bool _isTrue(Object? value) =>
      value == true || value == 1 || value == '1';

  static bool isChargeBadge(Object? text) => text == chargeBadge;

  static bool isChargeVideoJson(Map<String, dynamic> json) {
    if (_isTrue(json['is_upower_exclusive']) ||
        _isTrue(json['is_charging_arc']) ||
        _isTrue(json['is_charge_video']) ||
        _isTrue(json['badgepay']) ||
        json['pay_type'] == 'upower_exclusive') {
      return true;
    }
    final chargingPay = json['charging_pay'];
    if (chargingPay is Map && chargingPay['level'] != null) return true;
    final badge = json['badge'];
    if (badge is Map && isChargeBadge(badge['text'])) return true;
    final iconBadge = json['icon_badge'];
    if (iconBadge is Map && isChargeBadge(iconBadge['text'])) return true;
    final badges = json['badges'];
    if (badges is List) {
      for (final e in badges) {
        if (e is Map && isChargeBadge(e['text'])) return true;
      }
    }
    return false;
  }

  /// 返回 true 表示应过滤掉该视频
  static bool filterVideoJson(Object? json) =>
      hideChargeVideo &&
      json is Map &&
      isChargeVideoJson(json.cast<String, dynamic>());

  static bool isChargeDynamic(DynamicItemModel item) {
    final major = item.modules.moduleDynamic?.major;
    if (major == null) return false;
    if (major.blocked?.blockedType == 3) return true;
    if (major.type == 'MAJOR_TYPE_UPOWER_COMMON' ||
        major.upowerCommon != null) {
      return true;
    }
    return isChargeBadge(major.archive?.badge?.text) ||
        isChargeBadge(major.ugcSeason?.badge?.text) ||
        isChargeBadge(major.pgc?.badge?.text);
  }

  /// 返回 true 表示应过滤掉该动态（含转发原动态为充电专属的情况）
  static bool filterDynamic(DynamicItemModel item) =>
      hideChargeDynamic &&
      (isChargeDynamic(item) ||
          (item.orig != null && isChargeDynamic(item.orig!)));
}
