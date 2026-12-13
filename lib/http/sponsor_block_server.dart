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
/// 应用启动时以及每隔 [refreshInterval]，依次从 [serverListUrls] 的镜像中拉取服务器列表，
/// 并发探测各节点的 `/api/status/uptime` 可用性与往返延迟，
/// 选取延迟最低的可用节点写入 [SettingBoxKey.blockServer]。
/// 镜像全部失败时使用内置的 [fallbackServerUrls]；探测失败或全部节点不可用时保持原设置不变。
abstract final class SponsorBlockServer {
  /// 服务器列表镜像地址，按顺序尝试，取第一个成功返回的。
  /// 前几个为国内可直连的加速镜像，最后一个为官方原始地址（有代理时可用）。
  static const List<String> serverListUrls = <String>[
    'https://cdn.jsdmirror.com/gh/BilibiliSponsorBlock/server_list@main/data/servers.json',
    'https://gh-proxy.com/https://raw.githubusercontent.com/BilibiliSponsorBlock/server_list/main/data/servers.json',
    'https://fastly.jsdelivr.net/gh/BilibiliSponsorBlock/server_list@main/data/servers.json',
    'https://cdn.jsdelivr.net/gh/BilibiliSponsorBlock/server_list@main/data/servers.json',
    'https://raw.githubusercontent.com/BilibiliSponsorBlock/server_list/main/data/servers.json',
  ];

  /// 内置服务器节点，所有镜像均拉取失败时作为兜底直接使用。
  static const List<String> fallbackServerUrls = <String>[
    'https://bsb.prts.cc',
    'https://bsb.mugendaimewtype.com',
    'https://120-25-171-215.sslip.io',
    'https://bsb.nkbe.top',
    'https://bsb.958008.xyz',
    'https://bsb.nekoha149.dpdns.org',
    'https://bsbvc.nekoha149.dpdns.org',
    'https://bsb.yqu.moe',
    'https://bsb.9612306.xyz',
    'https://eo.bsb.9612306.xyz',
    'https://bsb.moemc.eu.org',
    'https://bili.vps-hz2-ali.wzjer.com',
    'https://bsb.0doo.dev',
    'https://bsb.konfan.cn',
    'https://bsb.wuyuan.dev',
    'https://bsb.zengjt.com',
  ];

  /// 自动刷新间隔
  static const Duration refreshInterval = Duration(hours: 6);

  /// 单次探测超时
  static const Duration _probeTimeout = Duration(seconds: 8);

  /// 拉取列表超时，比探测短，避免镜像不可用时等待过久
  static const Duration _listTimeout = Duration(seconds: 5);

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

  /// 依次尝试各镜像拉取并清洗服务器地址列表，全部失败时用内置列表兜底。
  static Future<List<String>> _fetchServerUrls() async {
    for (final String url in serverListUrls) {
      try {
        final Response<String> res = await _dio.get<String>(
          url,
          options: Options(
            connectTimeout: _listTimeout,
            receiveTimeout: _listTimeout,
          ),
        );
        if (res.statusCode != 200 || res.data == null) continue;
        final Object? decoded = jsonDecode(res.data!);
        if (decoded is Map && decoded['servers'] is List) {
          final List servers = decoded['servers'] as List;
          final List<String> result = servers
              .whereType<Map>()
              .map((Map item) => item['url'])
              .whereType<String>()
              .map(_normalizeUrl)
              .where(
                (String item) =>
                    item.startsWith('https://') || item.startsWith('http://'),
              )
              .toList();
          if (result.isNotEmpty) return result;
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('SponsorBlock server list mirror failed: $url -> $e');
        }
      }
    }
    if (kDebugMode) {
      debugPrint('SponsorBlock all mirrors failed, using built-in server list');
    }
    return fallbackServerUrls;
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
