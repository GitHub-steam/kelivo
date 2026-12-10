import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../eris/eris_brand.dart';
import '../../../theme/app_font_weights.dart';

class ProviderSponsorCard extends StatelessWidget {
  const ProviderSponsorCard({super.key, required this.providerKey});

  final String providerKey;

  @override
  Widget build(BuildContext context) {
    if (!ErisBrand.isErisProvider(providerKey)) {
      return const SizedBox.shrink();
    }

    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: cs.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cs.primary.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            ErisBrand.providerDescription,
            style: TextStyle(color: cs.onSurface.withValues(alpha: 0.85)),
          ),
          const SizedBox(height: 6),
          _link(context, label: '官网与领 Key：', url: ErisBrand.websiteUrl),
          const SizedBox(height: 4),
          _link(context, label: '模型广场：', url: ErisBrand.pricingUrl),
          const SizedBox(height: 4),
          _link(context, label: '在线充值：', url: ErisBrand.walletUrl),
          const SizedBox(height: 4),
          _link(context, label: '备用发卡站：', url: ErisBrand.storefrontUrl),
        ],
      ),
    );
  }

  Widget _link(
    BuildContext context, {
    required String label,
    required String url,
  }) {
    final cs = Theme.of(context).colorScheme;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: Semantics(
        link: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _openLink(url),
          child: Text.rich(
            TextSpan(
              text: label,
              style: TextStyle(color: cs.onSurface.withValues(alpha: 0.8)),
              children: [
                TextSpan(
                  text: url,
                  style: TextStyle(
                    color: cs.primary,
                    fontWeight: AppFontWeights.emphasis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openLink(String url) async {
    final uri = Uri.parse(url);
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened) await launchUrl(uri);
    } catch (_) {
      await launchUrl(uri);
    }
  }
}
