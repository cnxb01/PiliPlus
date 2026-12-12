import 'dart:async';
import 'dart:convert';

import 'package:PiliPlus/utils/accounts/account_manager/account_mgr.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;

/// 空降助手服务器自动选择。
///
/// 应用启动时以及每隔 [refreshInterval]，从 [serverListUrl] 拉取官方服务器列表，
/// 并发探测各节点的 `/api/status/uptime` 可用性与往返延迟，
/// 选取延迟最低的可用节点写入 [SettingBoxKey.blockServer]。
/// 探测失败或全部节点不可用时保持原设置不变。
abstract final class SponsorBlockServer {
  /// 官方服务器列表地址
  static const String serverListUrl =
      'https://raw.githubusercontent.com/BilibiliSponsorBlock/server_list/main/data/servers.json';

  /// 自动刷新间隔
  static const Duration refreshInterval = Duration(hours: 6);

  /// 单次探测超时
  static const Duration _probeTimeout = Duration(seconds: 8);

  /// 独立 Dio，避免把 B站 cookie 带到第三方服务器
  static final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: _probeTimeout,
      receiveTimeout: _probeTimeout,
      headers: {'user-agent': 'PiliPlus-SponsorBlock-AutoSelect'},
    ),
  );

  static Timer? _timer;
  static bool _selecting = false;

  /// 当前生效的服务器地址
  static String get currentServer => Pref.blockServer;

  /// 在应用启动、HTTP 初始化完成后调用：立即探测一次并开启定时刷新。
  static void start() {
    unawaited(selectBestServer());
    _timer?.cancel();
    _timer = Timer.periodic(refreshInterval, (Timer _) {
      unawaited(selectBestServer());
    });
  }

  /// 停止定时刷新。
  static void stop() {
    _timer?.cancel();
    _timer = null;
  }

  /// 拉取服务器列表、探测可用性并切换至最优服务器。
  ///
  /// 返回新的服务器地址；列表拉取失败或全部节点不可用时返回 `null`，
  /// 且不会改动当前设置。
  static Future<String?> selectBestServer() async {
    if (_selecting) return null;
    _selecting = true;
    try {
      final List<String> urls = await _fetchServerUrls();
      if (urls.isEmpty) return null;

      final List<_ProbeResult> results = await Future.wait(
        urls.map(_probe),
      );

      _ProbeResult? best;
      for (final _ProbeResult item in results) {
        final int? latency = item.latencyMs;
        if (latency == null) continue;
        if (best == null || latency < best.latencyMs!) {
          best = item;
        }
      }
      if (best == null) return null;

      await GStorage.setting.put(SettingBoxKey.blockServer, best.url);
      AccountManager.blockServer = best.url;

      if (kDebugMode) {
        debugPrint(
          'SponsorBlock auto server: ${best.url} (${best.latencyMs}ms)',
        );
      }
      return best.url;
    } catch (e) {
      if (kDebugMode) debugPrint('SponsorBlock auto select failed: $e');
      return null;
    } finally {
      _selecting = false;
    }
  }

  /// 拉取并清洗服务器地址列表。
  static Future<List<String>> _fetchServerUrls() async {
    final Response<String> res = await _dio.get<String>(serverListUrl);
    if (res.statusCode != 200 || res.data == null) return <String>[];

    final Object? decoded = jsonDecode(res.data!);
    if (decoded is Map && decoded['servers'] is List) {
      final List servers = decoded['servers'] as List;
      return servers
          .whereType<Map>()
          .map((Map item) => item['url'])
          .whereType<String>()
          .map(_normalizeUrl)
          .where(
            (String url) =>
                url.startsWith('https://') || url.startsWith('http://'),
          )
          .toList();
    }
    return <String>[];
  }

  /// 去掉末尾多余的 `/`，避免拼接出 `//api`。
  static String _normalizeUrl(String raw) {
    String url = raw.trim();
    while (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
    return url;
  }

  /// 探测单个服务器：返回延迟（毫秒），不可用则返回 `null`。
  static Future<_ProbeResult> _probe(String url) async {
    final Stopwatch stopwatch = Stopwatch()..start();
    try {
      final Response<String> res = await _dio.get<String>(
        '$url/api/status/uptime',
      );
      stopwatch.stop();
      final String? data = res.data;
      if (res.statusCode == 200 &&
          data != null &&
          double.tryParse(data.trim()) != null) {
        return _ProbeResult(url, stopwatch.elapsedMilliseconds);
      }
    } catch (_) {
      stopwatch.stop();
    }
    return _ProbeResult(url, null);
  }
}

class _ProbeResult {
  const _ProbeResult(this.url, this.latencyMs);

  final String url;
  final int? latencyMs;
}
