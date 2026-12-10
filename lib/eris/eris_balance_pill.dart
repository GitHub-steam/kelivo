import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/providers/settings_provider.dart';
import '../features/provider/widgets/provider_balance_badge.dart';
import '../theme/app_font_weights.dart';
import 'eris_assistant_sheet.dart';
import 'eris_brand.dart';

/// 主聊天顶栏常驻的艾莉丝草莓余额胶囊；未绑定令牌时引导一键绑定，点击展开消费流水与充值助手。
class ErisBalancePill extends StatelessWidget {
  const ErisBalancePill({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final cfg = settings.getProviderConfig(
      ErisBrand.providerKey,
      defaultName: ErisBrand.providerKey,
    );
    final hasKey = cfg.apiKey.trim().isNotEmpty;
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Center(
      child: Padding(
        padding: const EdgeInsets.only(right: 4),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () => showErisAssistantSheet(
            context,
            expandKeyEditor: !hasKey,
          ),
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 8 : 10,
              vertical: compact ? 4 : 5,
            ),
            decoration: BoxDecoration(
              color: hasKey
                  ? cs.primary.withValues(alpha: isDark ? 0.16 : 0.10)
                  : cs.primary.withValues(alpha: isDark ? 0.24 : 0.14),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: cs.primary.withValues(alpha: isDark ? 0.36 : 0.26),
                width: 0.8,
              ),
            ),
            child: hasKey
                ? ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 132),
                    child: ProviderBalanceBadge(
                      providerKey: ErisBrand.providerKey,
                      displayName: ErisBrand.providerKey,
                      color: cs.primary,
                      iconSize: 13,
                      style: TextStyle(
                        fontSize: compact ? 11 : 11.5,
                        fontWeight: AppFontWeights.semibold,
                      ),
                    ),
                  )
                : Text(
                    '🍓 绑定令牌',
                    style: TextStyle(
                      fontSize: compact ? 11 : 11.5,
                      fontWeight: AppFontWeights.semibold,
                      color: cs.primary,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
