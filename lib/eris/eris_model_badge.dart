import 'package:flutter/material.dart';

import '../theme/app_font_weights.dart';
import 'eris_brand.dart';

/// 在模型选择器中展示艾莉丝专属按次价格与抗截断续接能力胶囊。
class ErisModelBadgeChip extends StatelessWidget {
  const ErisModelBadgeChip({
    super.key,
    required this.modelId,
    this.compact = false,
  });

  final String modelId;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final badge = ErisBrand.modelBadgeFor(modelId);
    if (badge == null) return const SizedBox.shrink();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final Color fg;
    final Color bg;
    final Color border;

    if (badge.isPerCall) {
      fg = isDark ? const Color(0xFFFF9B8F) : const Color(0xFFC83E37);
      bg = fg.withValues(alpha: isDark ? 0.16 : 0.10);
      border = fg.withValues(alpha: isDark ? 0.35 : 0.25);
    } else if (badge.isAntiTrunc) {
      fg = isDark ? const Color(0xFFC4B5FD) : const Color(0xFF6D28D9);
      bg = fg.withValues(alpha: isDark ? 0.18 : 0.10);
      border = fg.withValues(alpha: isDark ? 0.38 : 0.26);
    } else {
      final cs = Theme.of(context).colorScheme;
      fg = cs.primary;
      bg = cs.primary.withValues(alpha: isDark ? 0.16 : 0.10);
      border = cs.primary.withValues(alpha: 0.28);
    }

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 5 : 6,
        vertical: compact ? 1.5 : 2,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: border, width: 0.7),
      ),
      child: Text(
        badge.label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: compact ? 10 : 10.5,
          height: 1.15,
          color: fg,
          fontWeight: AppFontWeights.semibold,
        ),
      ),
    );
  }
}
