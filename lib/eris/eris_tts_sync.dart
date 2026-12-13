import '../core/providers/settings_provider.dart';
import '../core/services/tts/network_tts.dart';
import 'eris_brand.dart';

/// 使用用户自有艾莉丝令牌同步预置内置 TTS 服务（按用户自身额度计费，不内置任何公用密钥）。
class ErisTtsSync {
  const ErisTtsSync._();

  static Future<void> syncWithApiKey(
    SettingsProvider settings,
    String rawApiKey, {
    String? baseUrl,
    bool selectIfUnset = true,
  }) async {
    final apiKey = rawApiKey.trim();
    if (apiKey.isEmpty) return;

    final effectiveBaseUrl = ErisBrand.normalizedBaseUrl(baseUrl);
    final current = List<TtsServiceOptions>.from(settings.ttsServices);
    final existingIdx = current.indexWhere(
      (s) => s.id == ErisBrand.ttsServiceId,
    );
    final erisTts = OpenAiTtsOptions(
      id: ErisBrand.ttsServiceId,
      enabled: true,
      name: ErisBrand.ttsServiceName,
      apiKey: apiKey,
      baseUrl: effectiveBaseUrl,
      model: ErisBrand.ttsModelId,
      voice: ErisBrand.ttsDefaultVoice,
    );

    if (existingIdx >= 0) {
      final existing = current[existingIdx];
      if (existing is OpenAiTtsOptions &&
          existing.name == erisTts.name &&
          existing.apiKey == erisTts.apiKey &&
          existing.baseUrl == erisTts.baseUrl &&
          existing.model == erisTts.model) {
        return;
      }
      current[existingIdx] = erisTts;
    } else {
      current.insert(0, erisTts);
    }

    await settings.setTtsServices(current);
    if (selectIfUnset && settings.selectedTtsServiceId == null) {
      await settings.setSelectedTtsServiceId(ErisBrand.ttsServiceId);
    }
  }
}
