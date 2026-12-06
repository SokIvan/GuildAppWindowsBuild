class AppConfig {
  /// Основной адрес, задаётся при сборке:
  /// flutter run --dart-define=API_BASE=http://10.0.2.2:8080
  static String get defaultBaseUrl {
    const override = String.fromEnvironment('API_BASE');
    if (override.isNotEmpty) return override;
    return 'http://localhost:8080';
  }

  /// Запасной адрес, задаётся при сборке (опционально):
  /// flutter build --dart-define=API_BACKUP=https://backup.com
  static String? get defaultBackupUrl {
    const override = String.fromEnvironment('API_BACKUP');
    return override.isNotEmpty ? override : null;
  }
}