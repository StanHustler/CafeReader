import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/design/app_theme.dart';
import '../../core/design/page_layout.dart';
import '../../data/repository/settings_repository.dart';
import '../dictionary/dictionary_page.dart';
import 'about_settings_page.dart';
import 'data_settings_page.dart';
import 'fsrs_settings_page.dart';
import 'mark_settings_page.dart';
import 'onedrive_settings_page.dart';
import 'reading_settings_page.dart';
import 'settings_widgets.dart';
import 'vocabulary_settings_page.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(appThemeProvider).valueOrNull ?? const AppTheme();
    return PageScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Settings',
            style: Theme.of(context).textTheme.displayMedium
                ?.copyWith(fontSize: 36),
          ),
          const SizedBox(height: 30),
          SettingsSection(
            title: 'General',
            children: [
              SettingsValueTile(
                icon: Icons.palette_outlined,
                title: 'Theme',
                value: '',
                trailing: Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: _ThemeSelector(
                    selected: theme.mode,
                    onSelected: (mode) => ref
                        .read(settingsRepositoryProvider)
                        .set('app_theme', mode.storageValue),
                  ),
                ),
              ),
              SettingsNavTile(
                icon: Icons.translate_outlined,
                title: 'Dictionary',
                onTap: () => _push(context, const DictionaryPage()),
              ),
            ],
          ),
          SettingsSection(
            title: 'Reading',
            children: [
              SettingsNavTile(
                icon: Icons.text_fields,
                title: 'Reading',
                onTap: () => _push(context, const ReadingSettingsPage()),
              ),
              SettingsNavTile(
                icon: Icons.auto_stories_outlined,
                title: 'Vocabulary',
                onTap: () => _push(context, const VocabularySettingsPage()),
              ),
              SettingsNavTile(
                icon: Icons.border_style_outlined,
                title: 'Mark',
                onTap: () => _push(context, const MarkSettingsPage()),
              ),
            ],
          ),
          SettingsSection(
            title: 'Learning',
            children: [
              SettingsNavTile(
                icon: Icons.school_outlined,
                title: 'FSRS review',
                onTap: () => _push(context, const FsrsSettingsPage()),
              ),
              SettingsNavTile(
                icon: Icons.storage_outlined,
                title: 'Data',
                onTap: () => _push(context, const DataSettingsPage()),
              ),
              SettingsNavTile(
                icon: Icons.cloud_outlined,
                title: 'OneDrive',
                onTap: () => _push(context, const OneDriveSettingsPage()),
              ),
            ],
          ),
          SettingsSection(
            title: 'About',
            children: [
              SettingsNavTile(
                icon: Icons.info_outline,
                title: 'About CafeReader',
                onTap: () => _push(context, const AboutSettingsPage()),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static void _push(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }
}

/// A compact four-way theme selector that sits at the trailing edge of
/// the Theme row, like the value controls on other settings rows.
class _ThemeSelector extends StatelessWidget {
  const _ThemeSelector({required this.selected, required this.onSelected});

  final AppThemeMode selected;
  final ValueChanged<AppThemeMode> onSelected;

  @override
  Widget build(BuildContext context) {
    final palette = CafePalette.of(context);
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: palette.surfaceMuted,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: palette.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final mode in AppThemeMode.values)
            Tooltip(
              message: mode.label,
              child: InkWell(
                onTap: () => onSelected(mode),
                customBorder: const StadiumBorder(),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  curve: Curves.easeOut,
                  width: 28,
                  height: 28,
                  margin: const EdgeInsets.symmetric(horizontal: 1),
                  decoration: BoxDecoration(
                    color: mode == selected
                        ? palette.surface
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: mode == selected
                          ? palette.line
                          : Colors.transparent,
                    ),
                  ),
                  child: Icon(
                    _iconFor(mode),
                    size: 15,
                    color: mode == selected ? palette.ink : palette.inkMuted,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  static IconData _iconFor(AppThemeMode mode) => switch (mode) {
    AppThemeMode.light => Icons.light_mode_outlined,
    AppThemeMode.dark => Icons.dark_mode_outlined,
    AppThemeMode.auto => Icons.brightness_auto_outlined,
    AppThemeMode.eink => Icons.contrast,
  };
}
