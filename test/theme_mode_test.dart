import 'package:cafereader/core/database/app_database.dart';
import 'package:cafereader/data/repository/settings_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('stored theme values map to the four modes', () {
    expect(AppThemeMode.fromStorage('light'), AppThemeMode.light);
    expect(AppThemeMode.fromStorage('dark'), AppThemeMode.dark);
    expect(AppThemeMode.fromStorage('auto'), AppThemeMode.auto);
    expect(AppThemeMode.fromStorage('eink'), AppThemeMode.eink);
    expect(AppThemeMode.fromStorage(null), AppThemeMode.light);
    expect(AppThemeMode.fromStorage('unknown'), AppThemeMode.light);
  });

  test('settings repository reads app_theme as a theme mode', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final repository = SettingsRepository(db, 'test-device');

    expect(
      repository.appThemeFromMap({'app_theme': 'auto'}).mode,
      AppThemeMode.auto,
    );
    expect(
      repository.appThemeFromMap({'app_theme': 'eink'}).mode,
      AppThemeMode.eink,
    );
    expect(repository.appThemeFromMap(const {}).mode, AppThemeMode.light);
  });
}
