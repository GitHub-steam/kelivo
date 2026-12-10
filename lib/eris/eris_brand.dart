/// 艾莉丝 AI 专属客户端统一品牌与配置隔离层。
/// 所有定制常量、默认接入点、余额查询规则与模型分组规则统一收口于此，
/// 避免在上游核心文件中散落硬编码，便于长期同步上游更新。
class ErisBrand {
  const ErisBrand._();

  static const String appName = '艾莉丝 AI';
  static const String appNameEn = 'Eris AI';
  static const String providerKey = '艾莉丝 AI';
  static const String providerIconAsset = 'assets/icons/eris-ai.png';

  static const String apiBaseUrl = 'https://api.ailisi.uk/v1';
  static const String websiteUrl = 'https://api.ailisi.uk';
  static const String pricingUrl = 'https://api.ailisi.uk/pricing';
  static const String walletUrl = 'https://api.ailisi.uk/wallet';
  static const String storefrontUrl = 'https://fkw.ailisi.uk';

  static const String repoSlug = 'GitHub-steam/kelivo';
  static const String repoUrl = 'https://github.com/GitHub-steam/kelivo';
  static const String releasesUrl =
      'https://github.com/GitHub-steam/kelivo/releases';
  static const String licenseUrl =
      'https://github.com/GitHub-steam/kelivo/blob/master/LICENSE';
  static const String upstreamRepoUrl = 'https://github.com/Chevey339/kelivo';

  static const String updateHost = 'api.ailisi.uk';
  static const String updateManifestPath = '/app/release.json';

  static const String qqGroupNumber = '1105880955';
  static const String qqGroupName = '艾莉丝草莓园（QQ群 1105880955）';

  static const String balanceApiUrl =
      'https://api.ailisi.uk/api/public/key-inspect';
  static const String balanceRequestBody = '{"key":"{{apiKey}}"}';
  static const String balanceResultPath = 'data.remain_quota / 50000';
  static const String defaultModelId = 'gemini-3.8-flash-once';

  static const String providerDescription =
      '艾莉丝 AI 官方统一网关：内置 0.1 🍓 起防薅穿按次特惠、抗截断自动续接、Prompt 缓存省钱与语音合成（1 元 = 10 🍓）。粘贴令牌即可直接对话，并自动刷新剩余草莓余额。';

  /// 首次安装开箱预置模型（按次特惠 + 抗截断 + 主力旗舰），用户也可随时点击「获取模型」拉取全量列表。
  static const List<String> defaultModels = <String>[
    'gemini-3.8-flash-once',
    'gemini-4-hydrogen-once',
    'gemini-3.7-flash-once',
    'gemini-4-neon-once',
    'gemini-4-argon-once',
    'gemini-4-carbon-once',
    'deepseek-v4.1-flash-once',
    'claude-sonnet-4-6-once',
    'deepseek-tts-once',
    'gemini-3.8-flash-antitrunc',
    'gemini-4-argon-antitrunc',
    'claude-sonnet-4-6-antitrunc',
    'deepseek-v4.1-flash-antitrunc',
    'gemini-3.8-flash',
    'gemini-4-argon',
    'claude-sonnet-4-6',
    'deepseek-v4.1-flash',
    'gpt-5.4',
  ];

  static bool isErisProvider(String key) {
    final normalized = key.trim().toLowerCase();
    return normalized == providerKey.toLowerCase() ||
        normalized == 'eris ai' ||
        normalized == 'eris' ||
        normalized.contains('艾莉丝') ||
        normalized.contains('ailisi');
  }

  /// 为艾莉丝专属按次模型与抗截断续接模型提供独立清晰的分组标签。
  static String? modelGroupOverride(String modelId) {
    final normalized = modelId.trim().toLowerCase();
    if (normalized.endsWith('-once')) {
      return '按次特惠';
    }
    if (normalized.endsWith('-antitrunc')) {
      return '抗截断续接';
    }
    return null;
  }

  /// 解析艾莉丝官方 key-inspect 接口响应，将限额/无限额令牌统一格式化为草莓余额。
  static String? tryFormatBalance(
    String providerKey,
    String? apiPath,
    dynamic decoded,
  ) {
    final path = (apiPath ?? '').trim().toLowerCase();
    final isOfficialInspect =
        path.contains('api.ailisi.uk/api/public/key-inspect') ||
        (isErisProvider(providerKey) && path.contains('/api/public/key-inspect'));
    if (!isOfficialInspect || decoded is! Map) {
      return null;
    }
    final data = decoded['data'];
    if (data is! Map) {
      return null;
    }
    final rawQuotaPerUnit = data['quota_per_unit'];
    final quotaPerUnit = rawQuotaPerUnit is num && rawQuotaPerUnit > 0
        ? rawQuotaPerUnit.toDouble()
        : 500000.0;
    // 1 元 = 10 🍓（quota_per_unit 对应 1 美元 = 10 🍓，故 1 🍓 = quota_per_unit / 10）
    final perStrawberry = quotaPerUnit / 10.0;
    final unlimited = data['unlimited_quota'] == true;
    final rawRemain = data['remain_quota'];
    final rawUsed = data['used_quota'];
    final remain = rawRemain is num ? rawRemain.toDouble() : 0.0;
    final used = rawUsed is num ? rawUsed.toDouble() : 0.0;

    if (unlimited) {
      if (used > 0) {
        return '无限 · 已用 ${(used / perStrawberry).toStringAsFixed(2)} 🍓';
      }
      return '无限额度';
    }
    return '${(remain / perStrawberry).toStringAsFixed(2)} 🍓';
  }
}
