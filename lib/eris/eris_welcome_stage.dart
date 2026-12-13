import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/providers/settings_provider.dart';
import '../icons/lucide_adapter.dart';
import '../shared/widgets/snackbar.dart';
import '../theme/app_font_weights.dart';
import 'eris_assistant_sheet.dart';
import 'eris_brand.dart';
import 'eris_key_service.dart';
import 'eris_tts_sync.dart';

/// 艾莉丝 AI 专属空对话欢迎画布：品牌视觉、零门槛剪贴板一键绑 Key 闭环与四大场景开聊卡。
class ErisWelcomeStage extends StatefulWidget {
  const ErisWelcomeStage({
    super.key,
    required this.topContentPadding,
    required this.bottomContentPadding,
    required this.onSelectScenario,
    this.footer,
  });

  final double topContentPadding;
  final double bottomContentPadding;
  final Future<void> Function(String modelId) onSelectScenario;
  final Widget? footer;

  @override
  State<ErisWelcomeStage> createState() => _ErisWelcomeStageState();
}

class _ErisWelcomeStageState extends State<ErisWelcomeStage> {
  final TextEditingController _keyController = TextEditingController();
  bool _binding = false;

  @override
  void dispose() {
    _keyController.dispose();
    super.dispose();
  }

  Future<void> _pasteAndFill() async {
    final clip = await Clipboard.getData(Clipboard.kTextPlain);
    final raw = clip?.text?.trim() ?? '';
    if (raw.isEmpty) {
      if (!mounted) return;
      showAppSnackBar(
        context,
        message: '剪贴板为空，请先去官网复制 sk- 令牌',
        type: NotificationType.error,
      );
      return;
    }
    _keyController.text = raw;
    _keyController.selection = TextSelection.collapsed(offset: raw.length);
  }

  Future<void> _bindKey() async {
    final raw = _keyController.text.trim();
    if (raw.isEmpty) {
      showAppSnackBar(
        context,
        message: '请先输入或粘贴以 sk- 开头的艾莉丝令牌',
        type: NotificationType.error,
      );
      return;
    }
    setState(() => _binding = true);
    try {
      final snap = await ErisKeyService.inspect(raw);
      if (!mounted) return;
      final settings = context.read<SettingsProvider>();
      final cfg = settings.getProviderConfig(
        ErisBrand.providerKey,
        defaultName: ErisBrand.providerKey,
      );
      final effectiveBaseUrl = cfg.baseUrl.trim().isEmpty
          ? ErisBrand.apiBaseUrl
          : cfg.baseUrl;
      List<String> syncedModels = cfg.models.isNotEmpty
          ? cfg.models
          : ErisBrand.defaultModels;
      var syncedFromServer = false;
      try {
        final fetched = await ErisKeyService.fetchAvailableModels(
          raw,
          baseUrl: effectiveBaseUrl,
        );
        if (fetched.isNotEmpty) {
          syncedModels = fetched;
          syncedFromServer = true;
        }
      } catch (_) {}

      if (!mounted) return;
      await settings.setProviderConfig(
        ErisBrand.providerKey,
        cfg.copyWith(
          enabled: true,
          apiKey: raw,
          baseUrl: effectiveBaseUrl,
          models: syncedModels,
          modelOverrides: ErisBrand.mergeDefaultModelOverrides(
            cfg.modelOverrides,
          ),
          balanceEnabled: true,
          balanceMethod: 'POST',
          balanceApiPath: ErisBrand.balanceApiUrl,
          balanceBody: ErisBrand.balanceRequestBody,
          balanceResultPath: ErisBrand.balanceResultPath,
          balanceRefreshOnReply: true,
        ),
      );
      await ErisTtsSync.syncWithApiKey(
        settings,
        raw,
        baseUrl: effectiveBaseUrl,
      );
      if (settings.currentModelProvider == null ||
          settings.currentModelId == null ||
          (syncedFromServer &&
              !syncedModels.contains(settings.currentModelId))) {
        final preferred = syncedModels.contains(ErisBrand.defaultModelId)
            ? ErisBrand.defaultModelId
            : syncedModels.first;
        await settings.setCurrentModel(ErisBrand.providerKey, preferred);
      }
      try {
        await settings.balanceRefresh.forProvider(ErisBrand.providerKey).query();
      } catch (_) {}

      if (!mounted) return;
      setState(() => _binding = false);
      showAppSnackBar(
        context,
        message: syncedFromServer
            ? '绑定成功！余额 ${snap.balanceLabel}，已同步 ${syncedModels.length} 个模型'
            : '绑定成功！余额 ${snap.balanceLabel}，已同步预配艾莉丝语音',
        type: NotificationType.success,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _binding = false);
      showAppSnackBar(
        context,
        message: e.toString().replaceFirst('Exception: ', ''),
        type: NotificationType.error,
      );
    }
  }

  Future<void> _openUrl(String url, {bool externalOnly = false}) {
    return ErisKeyService.openWebPage(url, externalOnly: externalOnly);
  }

  Future<void> _copyQQGroup() async {
    await Clipboard.setData(
      const ClipboardData(text: ErisBrand.qqGroupNumber),
    );
    if (!mounted) return;
    showAppSnackBar(
      context,
      message: '已复制官方 Q 群号：${ErisBrand.qqGroupNumber}（进群 @小助手 发 /领码 免费领邀请码）',
      type: NotificationType.success,
    );
  }

  IconData _scenarioIcon(ErisQuickScenario s) {
    if (s.isAntiTrunc) return Lucide.Shield;
    if (s.modelId.contains('claude')) return Lucide.Sparkles;
    if (s.modelId.contains('gpt')) return Lucide.Code;
    return Lucide.MessageSquare;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final settings = context.watch<SettingsProvider>();
    final cfg = settings.getProviderConfig(
      ErisBrand.providerKey,
      defaultName: ErisBrand.providerKey,
    );
    final hasKey = cfg.apiKey.trim().isNotEmpty;
    final activeModelId = settings.currentModelId ?? '';

    return Align(
      alignment: Alignment.topCenter,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          widget.topContentPadding + 24,
          20,
          widget.bottomContentPadding + 24,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 660),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // 品牌头像 + 柔和暖樱光环
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [
                      cs.primary.withValues(alpha: 0.45),
                      cs.primary.withValues(alpha: 0.12),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: cs.primary.withValues(alpha: isDark ? 0.22 : 0.16),
                      blurRadius: 24,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: ClipOval(
                  child: Image.asset(
                    ErisBrand.providerIconAsset,
                    width: 68,
                    height: 68,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                ErisBrand.appName,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: AppFontWeights.semibold,
                  color: cs.onSurface,
                  letterSpacing: 0.3,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                '1 元 = 1 🍓 · 0.01 🍓 起超值按次特惠 · 抗截断自动续接',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  color: cs.onSurface.withValues(alpha: 0.62),
                ),
              ),
              const SizedBox(height: 20),

              // 未绑定令牌时展示轻量 3 步新手引导 + 一键绑 Key 卡片
              if (!hasKey)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 18),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: cs.primary.withValues(alpha: isDark ? 0.13 : 0.07),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: cs.primary.withValues(alpha: isDark ? 0.32 : 0.24),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(Lucide.Sparkles, size: 17, color: cs.primary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '新手 3 步快速开聊（绑完自动隐藏）',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: AppFontWeights.semibold,
                                color: cs.onSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _guideStepRow(
                        context,
                        step: '1',
                        title: '领 2 🍓 新人试吃',
                        subtitle:
                            '加 Q 群 ${ErisBrand.qqGroupNumber} 发 @艾莉丝ovo 领码注册并绑定',
                        actionLabel: '复制群号',
                        onAction: _copyQQGroup,
                      ),
                      const SizedBox(height: 8),
                      _guideStepRow(
                        context,
                        step: '2',
                        title: '复制官网 sk- 令牌',
                        subtitle: '登录官网进入「API 密钥」页新建并复制你的令牌',
                        actionLabel: '去拿令牌',
                        onAction: () => _openUrl(ErisBrand.keysUrl),
                      ),
                      const SizedBox(height: 8),
                      _guideStepRow(
                        context,
                        step: '3',
                        title: '粘贴下方立即开聊',
                        subtitle: '自动同步全量可用模型、开启实时草莓余额与语音',
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _keyController,
                        maxLines: 1,
                        decoration: InputDecoration(
                          hintText: '粘贴 sk-... 令牌',
                          isDense: true,
                          filled: true,
                          fillColor: cs.surface,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          OutlinedButton.icon(
                            onPressed: _binding ? null : _pasteAndFill,
                            icon: const Icon(Lucide.Clipboard, size: 15),
                            label: const Text('剪贴板粘贴'),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: _binding ? null : _bindKey,
                              icon: _binding
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Lucide.Check, size: 16),
                              label: Text(_binding ? '同步中...' : '保存并同步模型'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 14,
                        runSpacing: 6,
                        children: [
                          InkWell(
                            onTap: () => _openUrl(ErisBrand.signUpUrl),
                            child: Text(
                              '还没账号？去官网注册 →',
                              style: TextStyle(
                                fontSize: 12,
                                color: cs.primary,
                                fontWeight: AppFontWeights.medium,
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: () => _openUrl(ErisBrand.pricingUrl),
                            child: Text(
                              '查看模型价格广场',
                              style: TextStyle(
                                fontSize: 12,
                                color: cs.onSurface.withValues(alpha: 0.7),
                                fontWeight: AppFontWeights.medium,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                )
              else
                // 已绑定令牌时展示轻量快捷入口条
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      _miniAction(
                        context,
                        icon: Lucide.Coins,
                        label: '余额与模型同步',
                        onTap: () => showErisAssistantSheet(context),
                      ),
                      _miniAction(
                        context,
                        icon: Lucide.Wallet,
                        label: '在线充值 / 盲盒',
                        onTap: () =>
                            _openUrl(ErisBrand.walletUrl, externalOnly: true),
                      ),
                      _miniAction(
                        context,
                        icon: Lucide.Sparkles,
                        label: '每日签到',
                        onTap: () => _openUrl(ErisBrand.rewardsUrl),
                      ),
                      _miniAction(
                        context,
                        icon: Lucide.Compass,
                        label: '模型广场',
                        onTap: () => _openUrl(ErisBrand.pricingUrl),
                      ),
                    ],
                  ),
                ),

              // 四大推荐场景一键切换卡
              LayoutBuilder(
                builder: (context, constraints) {
                  final twoCols = constraints.maxWidth >= 420;
                  final cardWidth = twoCols
                      ? (constraints.maxWidth - 10) / 2
                      : constraints.maxWidth;
                  return Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final scenario in ErisBrand.quickScenarios)
                        SizedBox(
                          width: cardWidth,
                          child: _scenarioCard(
                            context,
                            scenario: scenario,
                            active: activeModelId == scenario.modelId,
                          ),
                        ),
                    ],
                  );
                },
              ),

              if (widget.footer != null) ...[
                const SizedBox(height: 16),
                widget.footer!,
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _guideStepRow(
    BuildContext context, {
    required String step,
    required String title,
    required String subtitle,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: cs.surface.withValues(alpha: isDark ? 0.55 : 0.85),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.22)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: cs.primary.withValues(alpha: isDark ? 0.25 : 0.14),
              shape: BoxShape.circle,
            ),
            child: Text(
              step,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: AppFontWeights.semibold,
                color: cs.primary,
              ),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: AppFontWeights.semibold,
                    color: cs.onSurface,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 11,
                    color: cs.onSurface.withValues(alpha: 0.65),
                  ),
                ),
              ],
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(width: 6),
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: const Size(0, 28),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                actionLabel,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: AppFontWeights.semibold,
                  color: cs.primary,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _miniAction(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest.withValues(
            alpha: isDark ? 0.40 : 0.55,
          ),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: cs.outlineVariant.withValues(alpha: 0.25),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13.5, color: cs.primary),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: AppFontWeights.medium,
                color: cs.onSurface.withValues(alpha: 0.85),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _scenarioCard(
    BuildContext context, {
    required ErisQuickScenario scenario,
    required bool active,
  }) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final badgeColor = scenario.isAntiTrunc
        ? (isDark ? const Color(0xFFC4B5FD) : const Color(0xFF6D28D9))
        : cs.primary;

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () async {
        await widget.onSelectScenario(scenario.modelId);
        if (!context.mounted) return;
        showAppSnackBar(
          context,
          message: '已切换至 ${scenario.title}（${scenario.modelId}）',
          type: NotificationType.success,
        );
      },
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: active
              ? cs.primary.withValues(alpha: isDark ? 0.16 : 0.09)
              : cs.surfaceContainerHighest.withValues(
                  alpha: isDark ? 0.30 : 0.42,
                ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: active
                ? cs.primary.withValues(alpha: 0.45)
                : cs.outlineVariant.withValues(alpha: 0.26),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(_scenarioIcon(scenario), size: 16, color: badgeColor),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    scenario.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: AppFontWeights.semibold,
                      color: cs.onSurface,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: isDark ? 0.18 : 0.11),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    scenario.badge,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: AppFontWeights.semibold,
                      color: badgeColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              scenario.subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.35,
                color: cs.onSurface.withValues(alpha: 0.65),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
