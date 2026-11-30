class AiConfig {
  AiConfig._();

  static const String baseUrl = String.fromEnvironment(
    'AI_BASE_URL',
    defaultValue: 'https://router.bangunweb.com/v1',
  );

  static const String model = String.fromEnvironment(
    'AI_MODEL',
    defaultValue: 'deepseek-v4.1-flash',
  );

  static const String apiKey = String.fromEnvironment(
    'AI_API_KEY',
    defaultValue: '',
  );

  static const String backupApiKeysRaw = String.fromEnvironment(
    'AI_BACKUP_API_KEYS',
    defaultValue: '',
  );

  static List<String> parseApiKeys(String primary, String backupCsv) {
    final result = <String>[];
    final seen = <String>{};
    void addKey(String raw) {
      final clean = raw.trim();
      if (clean.isNotEmpty && seen.add(clean)) {
        result.add(clean);
      }
    }

    addKey(primary);
    for (final part in backupCsv.split(',')) {
      addKey(part);
    }
    return result;
  }

  static List<String> get allApiKeys => parseApiKeys(apiKey, backupApiKeysRaw);

  static bool get hasApiKey => allApiKeys.isNotEmpty;
}

