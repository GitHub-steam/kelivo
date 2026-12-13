import 'dart:convert';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import 'eris_brand.dart';

class ErisKeyLogEntry {
  const ErisKeyLogEntry({
    required this.createdAt,
    required this.type,
    required this.modelName,
    required this.strawberries,
    required this.promptTokens,
    required this.completionTokens,
    required this.useTimeSec,
  });

  final int createdAt;
  final int type;
  final String modelName;
  final double strawberries;
  final int promptTokens;
  final int completionTokens;
  final int useTimeSec;
}

class ErisKeySnapshot {
  const ErisKeySnapshot({
    required this.name,
    required this.maskedKey,
    required this.status,
    required this.unlimitedQuota,
    required this.remainStrawberries,
    required this.usedStrawberries,
    required this.group,
    required this.logs,
  });

  final String name;
  final String maskedKey;
  final int status;
  final bool unlimitedQuota;
  final double remainStrawberries;
  final double usedStrawberries;
  final String group;
  final List<ErisKeyLogEntry> logs;

  String get balanceLabel {
    if (unlimitedQuota) {
      if (usedStrawberries > 0) {
        return '无限 · 已用 ${usedStrawberries.toStringAsFixed(2)} 🍓';
      }
      return '无限额度';
    }
    return '${remainStrawberries.toStringAsFixed(2)} 🍓';
  }

  String get statusLabel {
    switch (status) {
      case 1:
        return '正常可用';
      case 2:
        return '已停用';
      case 3:
        return '已过期';
      case 4:
        return '额度耗尽';
      default:
        return '状态未知';
    }
  }

  bool get isHealthy => status == 1;
}

/// 面向客户端的艾莉丝公开查额与近期流水查询服务（严格使用用户本人传入的令牌）。
class ErisKeyService {
  const ErisKeyService._();

  static Future<ErisKeySnapshot> inspect(String rawApiKey) async {
    final key = rawApiKey.trim();
    if (key.isEmpty) {
      throw const FormatException('请先输入以 sk- 开头的艾莉丝令牌');
    }

    final response = await http
        .post(
          Uri.parse(ErisBrand.balanceApiUrl),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({'key': key}),
        )
        .timeout(const Duration(seconds: 15));

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map) {
      throw const FormatException('网关返回数据格式异常');
    }
    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        decoded['success'] != true) {
      final msg = (decoded['message'] ?? '令牌校验失败，请检查是否复制完整').toString();
      throw Exception(msg);
    }
    final data = decoded['data'];
    if (data is! Map) {
      throw const FormatException('网关未返回令牌明细');
    }

    final rawQpu = data['quota_per_unit'];
    final qpu = rawQpu is num && rawQpu > 0 ? rawQpu.toDouble() : 500000.0;
    // 1 元 = 1 🍓（quota_per_unit = 500000 即对应 1 🍓）
    final perBerry = qpu;

    final rawRemain = data['remain_quota'];
    final rawUsed = data['used_quota'];
    final remain = rawRemain is num ? rawRemain.toDouble() / perBerry : 0.0;
    final used = rawUsed is num ? rawUsed.toDouble() / perBerry : 0.0;

    final rawLogs = data['logs'];
    final logs = <ErisKeyLogEntry>[];
    if (rawLogs is List) {
      for (final row in rawLogs) {
        if (row is! Map) continue;
        final rawQuota = row['quota'];
        logs.add(
          ErisKeyLogEntry(
            createdAt: (row['created_at'] is num)
                ? (row['created_at'] as num).toInt()
                : 0,
            type: (row['type'] is num) ? (row['type'] as num).toInt() : 0,
            modelName: (row['model_name'] ?? '').toString(),
            strawberries: rawQuota is num
                ? rawQuota.toDouble() / perBerry
                : 0.0,
            promptTokens: (row['prompt_tokens'] is num)
                ? (row['prompt_tokens'] as num).toInt()
                : 0,
            completionTokens: (row['completion_tokens'] is num)
                ? (row['completion_tokens'] as num).toInt()
                : 0,
            useTimeSec: (row['use_time'] is num)
                ? (row['use_time'] as num).toInt()
                : 0,
          ),
        );
      }
    }

    return ErisKeySnapshot(
      name: (data['name'] ?? '').toString(),
      maskedKey: (data['masked_key'] ?? '').toString(),
      status: (data['status'] is num) ? (data['status'] as num).toInt() : 1,
      unlimitedQuota: data['unlimited_quota'] == true,
      remainStrawberries: remain,
      usedStrawberries: used,
      group: (data['group'] ?? 'auto').toString(),
      logs: logs,
    );
  }

  /// 按用户令牌实时拉取 /v1/models 全量可用模型，并按「按次特惠 → 抗截断续接 → 其他模型」有序排列。
  static Future<List<String>> fetchAvailableModels(
    String rawApiKey, {
    String? baseUrl,
  }) async {
    final key = rawApiKey.trim();
    if (key.isEmpty) {
      throw const FormatException('请先输入以 sk- 开头的艾莉丝令牌');
    }

    var root = (baseUrl ?? '').trim();
    if (root.isEmpty) {
      root = ErisBrand.apiBaseUrl;
    }
    while (root.endsWith('/')) {
      root = root.substring(0, root.length - 1);
    }
    final endpoint = root.endsWith('/v1') ? '$root/models' : '$root/v1/models';

    final response = await http
        .get(
          Uri.parse(endpoint),
          headers: <String, String>{
            'Authorization': 'Bearer $key',
            'Accept': 'application/json',
          },
        )
        .timeout(const Duration(seconds: 15));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('模型列表拉取失败（HTTP ${response.statusCode}）');
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map || decoded['data'] is! List) {
      throw const FormatException('网关返回的模型列表格式异常');
    }

    final seen = <String>{};
    final remoteIds = <String>[];
    for (final entry in decoded['data'] as List) {
      if (entry is! Map) continue;
      final id = (entry['id'] ?? '').toString().trim();
      if (id.isEmpty || !seen.add(id)) continue;
      remoteIds.add(id);
    }

    if (remoteIds.isEmpty) {
      return List<String>.from(ErisBrand.defaultModels);
    }

    final ordered = <String>[];
    final added = <String>{};

    // 1. 优先保留开箱精选排序（仅保留该令牌确实可用的模型）
    for (final preferred in ErisBrand.defaultModels) {
      if (seen.contains(preferred) && added.add(preferred)) {
        ordered.add(preferred);
      }
    }

    // 2. 其余按次特惠模型紧随其后
    final extraOnce = <String>[];
    final extraAntiTrunc = <String>[];
    final extraStandard = <String>[];
    for (final id in remoteIds) {
      if (added.contains(id)) continue;
      final lower = id.toLowerCase();
      if (lower.endsWith('-once')) {
        extraOnce.add(id);
      } else if (lower.endsWith('-antitrunc')) {
        extraAntiTrunc.add(id);
      } else {
        extraStandard.add(id);
      }
    }
    extraOnce.sort();
    extraAntiTrunc.sort();
    extraStandard.sort();

    ordered
      ..addAll(extraOnce)
      ..addAll(extraAntiTrunc)
      ..addAll(extraStandard);
    return ordered;
  }

  /// 智能打开艾莉丝站内网页：
  /// - 移动端浏览文档/广场/签到/拿令牌默认走应用内系统标签页（Chrome Custom Tabs / SafariView），免跳转且共享登录态；
  /// - 钱包充值页（externalOnly: true）或桌面端统一拉起系统浏览器，保障支付宝/微信支付回调稳定。
  static Future<void> openWebPage(
    String url, {
    bool externalOnly = false,
  }) async {
    final uri = Uri.parse(url);
    final isMobile =
        defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;

    if (isMobile && !externalOnly) {
      try {
        if (await launchUrl(uri, mode: LaunchMode.inAppBrowserView)) {
          return;
        }
      } catch (_) {}
    }

    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        await launchUrl(uri, mode: LaunchMode.platformDefault);
      }
    } catch (_) {
      await launchUrl(uri);
    }
  }
}
