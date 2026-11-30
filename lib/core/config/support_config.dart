class SupportConfig {
  SupportConfig._();

  static const String supportEmail = String.fromEnvironment(
    'SUPPORT_EMAIL',
    defaultValue: 'smartfisupport@gmail.com',
  );

  static const String web3FormsAccessKey = String.fromEnvironment(
    'WEB3FORMS_ACCESS_KEY',
    defaultValue: '',
  );

  static const String customRelayUrl = String.fromEnvironment(
    'SUPPORT_RELAY_URL',
    defaultValue: '',
  );

  static bool get hasWeb3FormsKey => web3FormsAccessKey.trim().isNotEmpty;
  static bool get hasCustomRelayUrl => customRelayUrl.trim().isNotEmpty;
  static bool get hasEmailRelay => hasWeb3FormsKey || hasCustomRelayUrl;
}
