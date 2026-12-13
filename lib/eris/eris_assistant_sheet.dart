import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/providers/settings_provider.dart';
import '../features/settings/pages/mobile_background_settings_page.dart';
import '../icons/lucide_adapter.dart';
import '../shared/widgets/snackbar.dart';
import '../theme/app_font_weights.dart';
import 'eris_brand.dart';
import 'eris_key_service.dart';
import 'eris_tts_sync.dart';

bool get _isDesktopPlatform {
  switch (defaultTargetPlatform) {
    case TargetPlatform.macOS:
    case TargetPlatform.windows:
    case TargetPlatform.linux:
      return true;
    case TargetPlatform.android:
    case TargetPlatform.iOS:
    case TargetPlatform.fuchsia:
      return false;
  }
}

/// 打开艾莉丝小助手面板（实时草莓余额、令牌绑定与近期消费流水）。
Future<void> showErisAssistantSheet(
  BuildContext context, {
  bool expandKeyEditor = false,
}) {
  if (_isDesktopPlatform) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480, maxHeight: 680),
          child: _ErisAssistantContent(
            expandKeyEditor: expandKeyEditor,
            isDialog: true,
          ),
        ),
      ),
    );
  }

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      builder: (_, scrollController) => _ErisAssistantContent(
        scrollController: scrollController,
        expandKeyEditor: expandKeyEditor,
        isDialog: false,
      ),
    ),
  );
}

class _ErisAssistantContent extends StatefulWidget {
  const _ErisAssistantContent({
    this.scrollController,
    required this.expandKeyEditor,
    required this.isDialog,
  });

  final ScrollController? scrollController;
  final bool expandKeyEditor;
  final bool isDialog;

  @override
  State<_ErisAssistantContent> createState() => _ErisAssistantContentState();
}

class _ErisAssistantContentState extends State<_ErisAssistantContent> {
  final TextEditingController _keyController = TextEditingController();
  ErisKeySnapshot? _snapshot;
  String? _error;
  bool _loading = false;
  bool _saving = false;
  bool _syncingModels = false;
  bool _editingKey = false;

  @override
  void initState() {
    super.initState();
    final cfg = context.read<SettingsProvider>().getProviderConfig(
      ErisBrand.providerKey,
      defaultName: ErisBrand.providerKey,
    );
    _keyController.text = cfg.apiKey;
    _editingKey = widget.expandKeyEditor || cfg.apiKey.trim().isEmpty;
    if (cfg.apiKey.trim().isNotEmpty) {
      _refresh(cfg.apiKey);
    }
  }

  @override
  void dispose() {
    _keyController.dispose();
    super.dispose();
  }

  Future<void> _refresh(String apiKey) async {
    final trimmed = apiKey.trim();
    if (trimmed.isEmpty) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final snap = await ErisKeyService.inspect(trimmed);
      if (!mounted) return;
      setState(() {
        _snapshot = snap;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final raw = data?.text?.trim() ?? '';
    if (raw.isEmpty) {
      if (!mounted) return;
      showAppSnackBar(
        context,
        message: '剪贴板为空，请先在官网复制 sk- 令牌',
        type: NotificationType.error,
      );
      return;
    }
    _keyController.text = raw;
    _keyController.selection = TextSelection.collapsed(offset: raw.length);
  }

  Future<void> _saveAndVerifyKey() async {
    final raw = _keyController.text.trim();
    if (raw.isEmpty) {
      showAppSnackBar(
        context,
        message: '请先粘贴以 sk- 开头的艾莉丝令牌',
        type: NotificationType.error,
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final snap = await ErisKeyService.inspect(raw);
      if (!mounted) return;
      final settings = context.read<SettingsProvider>();
      final current = settings.getProviderConfig(
        ErisBrand.providerKey,
        defaultName: ErisBrand.providerKey,
      );
      final effectiveBaseUrl = current.baseUrl.trim().isEmpty
          ? ErisBrand.apiBaseUrl
          : current.baseUrl;
      List<String> syncedModels = current.models.isNotEmpty
          ? current.models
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
      final updated = current.copyWith(
        enabled: true,
        apiKey: raw,
        baseUrl: effectiveBaseUrl,
        models: syncedModels,
        modelOverrides: ErisBrand.mergeDefaultModelOverrides(
          current.modelOverrides,
        ),
        balanceEnabled: true,
        balanceMethod: 'POST',
        balanceApiPath: ErisBrand.balanceApiUrl,
        balanceBody: ErisBrand.balanceRequestBody,
        balanceResultPath: ErisBrand.balanceResultPath,
        balanceRefreshOnReply: true,
      );
      await settings.setProviderConfig(ErisBrand.providerKey, updated);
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
      // 触发顶栏与模型列表余额即时刷新
      try {
        await settings.balanceRefresh.forProvider(ErisBrand.providerKey).query();
      } catch (_) {}

      if (!mounted) return;
      setState(() {
        _snapshot = snap;
        _saving = false;
        _editingKey = false;
      });
      showAppSnackBar(
        context,
        message: syncedFromServer
            ? '令牌验证成功！余额 ${snap.balanceLabel}，已同步 ${syncedModels.length} 个模型'
            : '令牌验证成功！当前余额：${snap.balanceLabel}',
        type: NotificationType.success,
      );
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString().replaceFirst('Exception: ', '');
      setState(() {
        _error = msg;
        _saving = false;
      });
      showAppSnackBar(context, message: msg, type: NotificationType.error);
    }
  }

  Future<void> _syncModels(String apiKey, String baseUrl) async {
    final trimmed = apiKey.trim();
    if (trimmed.isEmpty || _syncingModels) return;
    setState(() {
      _syncingModels = true;
      _error = null;
    });
    try {
      final fetched = await ErisKeyService.fetchAvailableModels(
        trimmed,
        baseUrl: baseUrl,
      );
      if (!mounted) return;
      final settings = context.read<SettingsProvider>();
      final current = settings.getProviderConfig(
        ErisBrand.providerKey,
        defaultName: ErisBrand.providerKey,
      );
      await settings.setProviderConfig(
        ErisBrand.providerKey,
        current.copyWith(
          models: fetched,
          modelOverrides: ErisBrand.mergeDefaultModelOverrides(
            current.modelOverrides,
          ),
        ),
      );
      if (!mounted) return;
      setState(() => _syncingModels = false);
      showAppSnackBar(
        context,
        message: '模型列表已更新，共 ${fetched.length} 个可用模型',
        type: NotificationType.success,
      );
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString().replaceFirst('Exception: ', '');
      setState(() {
        _syncingModels = false;
        _error = msg;
      });
      showAppSnackBar(context, message: msg, type: NotificationType.error);
    }
  }

  Future<void> _switchGatewayLine(bool useCnDirect) async {
    final settings = context.read<SettingsProvider>();
    final current = settings.getProviderConfig(
      ErisBrand.providerKey,
      defaultName: ErisBrand.providerKey,
    );
    final targetBaseUrl = useCnDirect
        ? ErisBrand.cnApiBaseUrl
        : ErisBrand.apiBaseUrl;
    if (ErisBrand.normalizedBaseUrl(current.baseUrl) == targetBaseUrl) {
      return;
    }
    await settings.setProviderConfig(
      ErisBrand.providerKey,
      current.copyWith(
        baseUrl: targetBaseUrl,
        modelOverrides: ErisBrand.mergeDefaultModelOverrides(
          current.modelOverrides,
        ),
        balanceApiPath: ErisBrand.balanceApiUrl,
        balanceResultPath: ErisBrand.balanceResultPath,
      ),
    );
    if (current.apiKey.trim().isNotEmpty) {
      await ErisTtsSync.syncWithApiKey(
        settings,
        current.apiKey,
        baseUrl: targetBaseUrl,
      );
    }
    if (!mounted) return;
    showAppSnackBar(
      context,
      message: useCnDirect
          ? '已切至国内免梯专线（cn.ailisi.uk:2053），关梯子直连更稳'
          : '已切回主站默认线路（api.ailisi.uk）',
      type: NotificationType.success,
    );
  }

  Future<void> _openBackgroundKeepAlive() async {
    final nav = Navigator.of(context);
    await nav.maybePop();
    await nav.push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const MobileBackgroundSettingsPage(),
      ),
    );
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
      message: '已复制官方交流群号：${ErisBrand.qqGroupNumber}（艾莉丝草莓园）',
      type: NotificationType.success,
    );
  }

  String _formatTimestamp(int unixSec) {
    if (unixSec <= 0) return '-';
    final dt = DateTime.fromMillisecondsSinceEpoch(unixSec * 1000);
    String two(int n) => n < 10 ? '0$n' : '$n';
    return '${two(dt.month)}-${two(dt.day)} ${two(dt.hour)}:${two(dt.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cfg = context.watch<SettingsProvider>().getProviderConfig(
      ErisBrand.providerKey,
      defaultName: ErisBrand.providerKey,
    );
    final hasKey = cfg.apiKey.trim().isNotEmpty;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        18,
        widget.isDialog ? 16 : 10,
        18,
        MediaQuery.viewInsetsOf(context).bottom + 18,
      ),
      child: ListView(
        controller: widget.scrollController,
        shrinkWrap: widget.isDialog,
        children: [
          if (!widget.isDialog)
            Center(
              child: Container(
                width: 38,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: cs.onSurface.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.asset(
                  ErisBrand.providerIconAsset,
                  width: 40,
                  height: 40,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '艾莉丝草莓助手',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: AppFontWeights.semibold,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _snapshot?.maskedKey.isNotEmpty == true
                          ? '${_snapshot!.maskedKey} · ${_snapshot!.statusLabel}'
                          : '1 元 = 1 🍓 · 0.01 🍓 起超值按次特惠 & 抗截断续接',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: cs.onSurface.withValues(alpha: 0.62),
                      ),
                    ),
                  ],
                ),
              ),
              if (hasKey)
                IconButton(
                  tooltip: '刷新余额与流水',
                  onPressed: _loading ? null : () => _refresh(cfg.apiKey),
                  icon: _loading
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: cs.primary,
                          ),
                        )
                      : Icon(Lucide.RefreshCw, size: 18, color: cs.primary),
                ),
              IconButton(
                tooltip: '关闭',
                onPressed: () => Navigator.of(context).maybePop(),
                icon: Icon(Lucide.X, size: 18, color: cs.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // 余额概览卡
          if (_snapshot != null) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: cs.primary.withValues(alpha: isDark ? 0.14 : 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: cs.primary.withValues(alpha: isDark ? 0.30 : 0.22),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '当前可用余额',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: cs.onSurface.withValues(alpha: 0.65),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _snapshot!.unlimitedQuota
                              ? '无限额度'
                              : '${_snapshot!.remainStrawberries.toStringAsFixed(2)} 🍓',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: AppFontWeights.semibold,
                            color: cs.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '累计已消耗',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: cs.onSurface.withValues(alpha: 0.65),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${_snapshot!.usedStrawberries.toStringAsFixed(2)} 🍓',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: AppFontWeights.semibold,
                          color: cs.onSurface.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          // 接入线路一键切换（主站默认 / 国内免梯专线）
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest.withValues(
                alpha: isDark ? 0.30 : 0.42,
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: cs.outlineVariant.withValues(alpha: 0.28),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Lucide.Globe, size: 15, color: cs.primary),
                    const SizedBox(width: 6),
                    Text(
                      '网关线路切换',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: AppFontWeights.semibold,
                        color: cs.onSurface,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      ErisBrand.isCnDirectLine(cfg.baseUrl)
                          ? '当前：国内免梯专线'
                          : '当前：主站默认',
                      style: TextStyle(
                        fontSize: 11,
                        color: cs.primary,
                        fontWeight: AppFontWeights.medium,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _lineOptionButton(
                        context,
                        title: '主站默认',
                        subtitle: '正常地区优先',
                        selected: !ErisBrand.isCnDirectLine(cfg.baseUrl),
                        onTap: () => _switchGatewayLine(false),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _lineOptionButton(
                        context,
                        title: '国内免梯专线',
                        subtitle: '福建/校园网/易断连',
                        selected: ErisBrand.isCnDirectLine(cfg.baseUrl),
                        onTap: () => _switchGatewayLine(true),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 快捷操作按钮行
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _quickChip(
                context,
                icon: Lucide.Wallet,
                label: '在线充值',
                onTap: () =>
                    _openUrl(ErisBrand.walletUrl, externalOnly: true),
              ),
              _quickChip(
                context,
                icon: Lucide.Sparkles,
                label: '每日签到 / 盲盒',
                onTap: () => _openUrl(ErisBrand.rewardsUrl),
              ),
              if (hasKey)
                _quickChip(
                  context,
                  icon: Lucide.Layers,
                  label: _syncingModels
                      ? '同步模型中...'
                      : '同步模型 (${cfg.models.length})',
                  onTap: () => _syncModels(cfg.apiKey, cfg.baseUrl),
                ),
              if (!_isDesktopPlatform)
                _quickChip(
                  context,
                  icon: Lucide.Shield,
                  label: '后台保活防断流',
                  onTap: _openBackgroundKeepAlive,
                ),
              _quickChip(
                context,
                icon: Lucide.Compass,
                label: '模型广场',
                onTap: () => _openUrl(ErisBrand.pricingUrl),
              ),
              _quickChip(
                context,
                icon: Lucide.Copy,
                label: 'Q 群 ${ErisBrand.qqGroupNumber}',
                onTap: _copyQQGroup,
              ),
              _quickChip(
                context,
                icon: Lucide.KeyRound,
                label: _editingKey ? '收起令牌设置' : (hasKey ? '更换令牌' : '绑定令牌'),
                onTap: () => setState(() => _editingKey = !_editingKey),
              ),
            ],
          ),

          // 令牌绑定 / 更换区域
          if (_editingKey) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: cs.surfaceContainerHighest.withValues(
                  alpha: isDark ? 0.35 : 0.45,
                ),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: cs.outlineVariant.withValues(alpha: 0.35),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '填入艾莉丝 AI 令牌（同步配置语音朗读，按本人额度扣费）',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: AppFontWeights.medium,
                      color: cs.onSurface.withValues(alpha: 0.85),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _keyController,
                    obscureText: false,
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
                        onPressed: _saving ? null : _pasteFromClipboard,
                        icon: const Icon(Lucide.Clipboard, size: 15),
                        label: const Text('粘贴'),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _saving ? null : _saveAndVerifyKey,
                          icon: _saving
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Lucide.Check, size: 16),
                          label: Text(_saving ? '校验中...' : '保存并验证余额'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(6),
                      onTap: () => _openUrl(ErisBrand.keysUrl),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text(
                          '还没有令牌？前往官网拿 sk- 令牌（绑 Q 群领 2 🍓）→',
                          style: TextStyle(
                            fontSize: 12,
                            color: cs.primary,
                            fontWeight: AppFontWeights.medium,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: TextStyle(fontSize: 12.5, color: cs.error),
            ),
          ],

          // 近期消费流水（复用 /api/public/key-inspect 返回的 logs）
          if (_snapshot != null) ...[
            const SizedBox(height: 16),
            Text(
              '近期草莓消耗流水（最近 ${_snapshot!.logs.length} 条）',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: AppFontWeights.semibold,
                color: cs.onSurface.withValues(alpha: 0.72),
              ),
            ),
            const SizedBox(height: 8),
            if (_snapshot!.logs.isEmpty)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '暂无调用记录，现在就可以挑一个按次模型开始对话啦！',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: cs.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              )
            else
              for (final log in _snapshot!.logs)
                Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerHighest.withValues(
                      alpha: isDark ? 0.30 : 0.42,
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              log.modelName.isEmpty ? '模型调用' : log.modelName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: AppFontWeights.medium,
                                color: cs.onSurface,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${_formatTimestamp(log.createdAt)} · ${log.promptTokens}/${log.completionTokens} tok · ${log.useTimeSec}s',
                              style: TextStyle(
                                fontSize: 11,
                                color: cs.onSurface.withValues(alpha: 0.58),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        log.strawberries > 0
                            ? '-${log.strawberries.toStringAsFixed(3)} 🍓'
                            : '免单',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: AppFontWeights.semibold,
                          color: log.strawberries > 0
                              ? cs.primary
                              : Colors.green,
                        ),
                      ),
                    ],
                  ),
                ),
          ],
        ],
      ),
    );
  }

  Widget _lineOptionButton(
    BuildContext context, {
    required String title,
    required String subtitle,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? cs.primary.withValues(alpha: isDark ? 0.20 : 0.12)
              : cs.surface.withValues(alpha: isDark ? 0.55 : 0.85),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected
                ? cs.primary.withValues(alpha: 0.55)
                : cs.outlineVariant.withValues(alpha: 0.25),
            width: selected ? 1.1 : 0.8,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: AppFontWeights.semibold,
                color: selected ? cs.primary : cs.onSurface,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                color: cs.onSurface.withValues(alpha: 0.62),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _quickChip(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest.withValues(
            alpha: isDark ? 0.42 : 0.58,
          ),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: cs.outlineVariant.withValues(alpha: 0.25),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: cs.primary),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: AppFontWeights.medium,
                color: cs.onSurface.withValues(alpha: 0.9),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
