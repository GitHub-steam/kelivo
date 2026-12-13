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
  static const String cnApiBaseUrl = 'https://cn.ailisi.uk:2053/v1';
  static const String websiteUrl = 'https://api.ailisi.uk';
  static const String signUpUrl = 'https://api.ailisi.uk/sign-up';
  static const String keysUrl = 'https://api.ailisi.uk/keys';
  static const String pricingUrl = 'https://api.ailisi.uk/pricing';
  static const String walletUrl = 'https://api.ailisi.uk/wallet';
  static const String rewardsUrl = 'https://api.ailisi.uk/rewards';
  static const String storefrontUrl = 'https://fkw.ailisi.uk';

  static const String ttsServiceId = 'eris_tts_official';
  static const String ttsServiceName = '艾莉丝语音 (0.05🍓/次)';
  static const String ttsModelId = 'deepseek-tts-once';
  static const String ttsDefaultVoice = 'stella';

  static const String repoSlug = 'GitHub-steam/kelivo';
  static const String repoUrl = 'https://github.com/GitHub-steam/kelivo';
  static const String releasesUrl =
      'https://github.com/GitHub-steam/kelivo/releases';
  static const String licenseUrl =
      'https://github.com/GitHub-steam/kelivo/blob/master/LICENSE';
  static const String upstreamRepoUrl = 'https://github.com/Chevey339/kelivo';

  static const String updateHost = 'api.ailisi.uk';
  static const String updateManifestPath = '/app/release.json';

  static const String qqGroupNumber = '1043654459';
  static const String qqGroupName = '艾莉丝草莓园（QQ群 1043654459）';

  static const String balanceApiUrl =
      'https://api.ailisi.uk/api/public/key-inspect';
  static const String balanceRequestBody = '{"key":"{{apiKey}}"}';
  static const String balanceResultPath = 'data.remain_quota / 500000';
  static const String legacyBalanceResultPath = 'data.remain_quota / 50000';
  static const String defaultModelId = 'gemini-3.8-flash-once';

  static const String providerDescription =
      '艾莉丝 AI 官方统一网关：1 元 = 1 🍓（0.01 🍓 起超值按次特惠、抗截断自动续接、Prompt 缓存省钱与语音合成），内置主站与国内免梯专线一键切换。粘贴令牌即可直接对话，并自动刷新剩余草莓余额。';

  /// 首次安装开箱预置模型（按次特惠 + 抗截断 + 主力旗舰），用户也可随时点击「同步模型」拉取全量列表。
  static const List<String> defaultModels = <String>[
    'gemini-3.8-flash-once',
    'gemini-4-hydrogen-once',
    'gemini-3.1-pro-preview-once',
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

  static const Map<String, dynamic> _geminiReasoningSpec = <String, dynamic>{
    'type': 'chat',
    'input': <String>['text', 'image'],
    'output': <String>['text'],
    'abilities': <String>['tool', 'reasoning'],
    'reasoning': <String, dynamic>{'dialect': 'openaiReasoningEffort'},
  };

  static const Map<String, dynamic> _textReasoningSpec = <String, dynamic>{
    'type': 'chat',
    'input': <String>['text'],
    'output': <String>['text'],
    'abilities': <String>['tool', 'reasoning'],
    'reasoning': <String, dynamic>{'dialect': 'openaiReasoningEffort'},
  };

  /// 为艾莉丝网关新增的 Gemini 4 / 3.8 / 3.1 与 -once/-antitrunc 变体声明推理与识图能力，
  /// 避免通用模型库未收录新模型 ID 时丢失思考档位调节与识图入口。
  static const Map<String, dynamic> defaultModelOverrides = <String, dynamic>{
        'gemini-3.8-flash': _geminiReasoningSpec,
        'gemini-3.8-flash-once': _geminiReasoningSpec,
        'gemini-3.8-flash-antitrunc': _geminiReasoningSpec,
        'gemini-3.1-pro-preview': _geminiReasoningSpec,
        'gemini-3.1-pro-preview-once': _geminiReasoningSpec,
        'gemini-4-hydrogen': _geminiReasoningSpec,
        'gemini-4-hydrogen-once': _geminiReasoningSpec,
        'gemini-4-neon': _geminiReasoningSpec,
        'gemini-4-neon-once': _geminiReasoningSpec,
        'gemini-4-argon': _geminiReasoningSpec,
        'gemini-4-argon-once': _geminiReasoningSpec,
        'gemini-4-argon-antitrunc': _geminiReasoningSpec,
        'gemini-4-carbon': _geminiReasoningSpec,
        'gemini-4-carbon-once': _geminiReasoningSpec,
        'claude-sonnet-4-6': _geminiReasoningSpec,
        'claude-sonnet-4-6-once': _geminiReasoningSpec,
        'claude-sonnet-4-6-antitrunc': _geminiReasoningSpec,
        'deepseek-v4.1-flash': _textReasoningSpec,
        'deepseek-v4.1-flash-once': _textReasoningSpec,
        'deepseek-v4.1-flash-antitrunc': _textReasoningSpec,
      };

  static Map<String, dynamic> mergeDefaultModelOverrides(
    Map<String, dynamic> existing,
  ) {
    final merged = Map<String, dynamic>.from(existing);
    for (final entry in defaultModelOverrides.entries) {
      merged.putIfAbsent(entry.key, () => entry.value);
    }
    return merged;
  }

  static bool isCnDirectLine(String? baseUrl) {
    final normalized = (baseUrl ?? '').trim().toLowerCase();
    return normalized.contains('cn.ailisi.uk');
  }

  static String normalizedBaseUrl(String? raw) {
    final trimmed = (raw ?? '').trim();
    return trimmed.isEmpty ? apiBaseUrl : trimmed;
  }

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

  /// 为艾莉丝专属按次模型与抗截断续接模型提供可视化价格/能力标签（1 元 = 1 🍓）。
  static ErisModelBadge? modelBadgeFor(String modelId) {
    final id = modelId.trim().toLowerCase();
    switch (id) {
      case 'deepseek-v4.1-flash-once':
        return const ErisModelBadge(label: '0.01🍓/次', isPerCall: true);
      case 'gemini-3.8-flash-once':
        return const ErisModelBadge(label: '0.016🍓/次', isPerCall: true);
      case 'gemini-4-hydrogen-once':
        return const ErisModelBadge(label: '0.028🍓/次', isPerCall: true);
      case 'deepseek-tts-once':
        return const ErisModelBadge(label: '0.05🍓/次·语音', isPerCall: true);
      case 'claude-sonnet-4-6-once':
        return const ErisModelBadge(label: '0.06🍓/次', isPerCall: true);
      case 'gemini-3.1-pro-preview-once':
        return const ErisModelBadge(label: '0.1🍓/次', isPerCall: true);
      case 'gemini-4-neon-once':
        return const ErisModelBadge(label: '0.12🍓/次', isPerCall: true);
      case 'gemini-4-argon-once':
        return const ErisModelBadge(label: '0.16🍓/次', isPerCall: true);
      case 'gemini-4-carbon-once':
        return const ErisModelBadge(label: '0.32🍓/次', isPerCall: true);
    }
    if (id.endsWith('-once')) {
      return const ErisModelBadge(label: '按次特惠', isPerCall: true);
    }
    if (id.endsWith('-antitrunc')) {
      return const ErisModelBadge(label: '抗截断续接', isAntiTrunc: true);
    }
    return null;
  }

  static const List<ErisQuickScenario> quickScenarios = <ErisQuickScenario>[
    ErisQuickScenario(
      title: '按次省钱畅聊',
      subtitle: '64K 上下文一口价，日常对话超高性价比',
      badge: '0.016🍓/次',
      modelId: 'gemini-3.8-flash-once',
      isPerCall: true,
    ),
    ErisQuickScenario(
      title: '抗截断长文续写',
      subtitle: '服务端智能自动续接，万字长文与状态栏不断流',
      badge: '抗截断续接',
      modelId: 'gemini-4-argon-antitrunc',
      isAntiTrunc: true,
    ),
    ErisQuickScenario(
      title: '角色扮演 & 细腻文笔',
      subtitle: 'Claude 旗舰文风按次直连，沉浸式剧情演绎',
      badge: '0.06🍓/次',
      modelId: 'claude-sonnet-4-6-once',
      isPerCall: true,
    ),
    ErisQuickScenario(
      title: '旗舰代码 & 深度推理',
      subtitle: 'GPT-5.4 标准官渠，精准排错与系统架构设计',
      badge: '官渠旗舰',
      modelId: 'gpt-5.4',
    ),
  ];

  /// 解析艾莉丝官方 key-inspect 接口响应，将限额/无限额令牌统一格式化为草莓余额（1 元 = 1 🍓）。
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
    // 1 元 = 1 🍓（quota_per_unit = 500000 即对应 1 🍓）
    final perStrawberry = quotaPerUnit;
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

class ErisModelBadge {
  const ErisModelBadge({
    required this.label,
    this.isPerCall = false,
    this.isAntiTrunc = false,
  });

  final String label;
  final bool isPerCall;
  final bool isAntiTrunc;
}

class ErisQuickScenario {
  const ErisQuickScenario({
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.modelId,
    this.isPerCall = false,
    this.isAntiTrunc = false,
  });

  final String title;
  final String subtitle;
  final String badge;
  final String modelId;
  final bool isPerCall;
  final bool isAntiTrunc;
}
