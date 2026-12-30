import '../../../shared/widgets/app_drawer.dart';
import '../../../shared/widgets/main_navigation.dart';
import '../../../shared/widgets/depth_icon.dart';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../shared/widgets/action_helpers.dart';
import '../../library/providers/library_provider.dart';
import '../../challenges/providers/activity_provider.dart';
import '../../reader/repositories/reader_repository.dart';
import '../../reader/services/ebook_storage.dart';
import '../providers/profile_provider.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  List<Map<String, Object?>> _downloads = [];
  bool _busy = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (!mounted) {
      return;
    }
    await perform(context, () async {
      final id = context.read<ProfileProvider>().active!.id;
      final rows = await context.read<ReaderRepository>().downloads(id);
      if (mounted) {
        setState(() => _downloads = rows);
      }
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    await perform(context, action);
    if (mounted) {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<ProfileProvider>();
    final id = profile.active!.id;
    final library = context.read<LibraryProvider>();
    final storage = context.read<EbookStorage>();
    final activity = context.read<ActivityProvider>();
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      drawer: const AppDrawer(),
      bottomNavigationBar: const MainNavigation(currentIndex: 4),
      appBar: AppBar(
        leading: const AppMenuButton(),
        title: const Text('Settings'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 36),
        children: [
          if (_busy) const LinearProgressIndicator(),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: const LinearGradient(
                colors: [Color(0xFF233B89), Color(0xFF536FD1)],
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x30304489),
                  blurRadius: 16,
                  offset: Offset(0, 7),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(
                    Icons.person_rounded,
                    color: Colors.white,
                    size: 32,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'LOCAL PROFILE',
                        style: TextStyle(
                          color: Color(0xFFCFDBFF),
                          fontSize: 10,
                          letterSpacing: 1.2,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        profile.active!.name,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 3),
                      const Text(
                        'Stored on this device',
                        style: TextStyle(
                          color: Color(0xFFD5E0FF),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Edit profile',
                  onPressed: _busy
                      ? null
                      : () async {
                          final name = await askText(
                            context,
                            'Edit profile',
                            initial: profile.active!.name,
                          );
                          if (name != null && mounted)
                            await _run(() => profile.rename(name));
                        },
                  icon: const Icon(Icons.edit_rounded, color: Colors.white),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          _section(context, 'Profile', Icons.person_outline_rounded, [
            _row(
              context,
              Icons.switch_account_outlined,
              'Switch profile',
              'Choose another local profile',
              onTap: () => Navigator.pushNamed(context, '/profile'),
            ),
            _divider(context),
            _row(
              context,
              Icons.logout_rounded,
              'Log out',
              'Keep this profile and its data',
              onTap: _busy ? null : () => _run(() => profile.select(null)),
            ),
          ]),
          const SizedBox(height: 20),
          _section(context, 'Appearance & reading', Icons.tune_rounded, [
            Padding(
              padding: const EdgeInsets.all(16),
              child: DropdownButtonFormField<String>(
                key: ValueKey(profile.preferences['theme']),
                initialValue: profile.preferences['theme'] ?? 'system',
                decoration: const InputDecoration(
                  labelText: 'Theme',
                  prefixIcon: Icon(Icons.palette_outlined),
                ),
                items: [
                  for (final mode in ['system', 'light', 'dark'])
                    DropdownMenuItem(value: mode, child: Text(mode)),
                ],
                onChanged: _busy
                    ? null
                    : (value) =>
                          _run(() => profile.setPreference('theme', value!)),
              ),
            ),
            _divider(context),
            _row(
              context,
              Icons.timer_outlined,
              'Daily reading goal',
              '${profile.preferences['daily_minutes'] ?? '15'} minutes',
              onTap: _busy
                  ? null
                  : () async {
                      final value = await askText(
                        context,
                        'Daily reading goal',
                        initial: profile.preferences['daily_minutes'] ?? '15',
                        number: true,
                        label: 'Minutes (1–240)',
                      );
                      if (value == null || !mounted) return;
                      await _run(() async {
                        final minutes = int.tryParse(value) ?? 0;
                        if (minutes < 1 || minutes > 240)
                          throw ArgumentError(
                            'Choose between 1 and 240 minutes.',
                          );
                        await profile.setPreference(
                          'daily_minutes',
                          '$minutes',
                        );
                        activity.dailyMinutes = minutes;
                        await activity.refresh();
                      });
                    },
            ),
            _divider(context),
            _row(
              context,
              Icons.text_fields_rounded,
              'Reader text size',
              "${profile.preferences['font_size'] ?? '20'} pt · Change in the reader",
            ),
          ]),
          const SizedBox(height: 20),
          _section(context, 'Downloaded ebooks', Icons.download_outlined, [
            if (_downloads.isEmpty)
              _row(
                context,
                Icons.cloud_download_outlined,
                'No downloads yet',
                'Downloaded books will appear here',
              ),
            for (final download in _downloads)
              _row(
                context,
                Icons.menu_book_outlined,
                download['title'] as String,
                '${((download['bytes'] as int) / (1024 * 1024)).toStringAsFixed(1)} MB',
                trailing: IconButton(
                  tooltip: 'Delete download',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: _busy
                      ? null
                      : () => _run(() async {
                          if (!await confirm(
                            context,
                            'Delete download?',
                            'You can download it again while online.',
                          ))
                            return;
                          if (!mounted) return;
                          await storage.remove(
                            id,
                            download['book_id'] as String,
                          );
                          await library.refresh();
                          await _load();
                        }),
                ),
              ),
            if (_downloads.isNotEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.delete_sweep_outlined),
                    label: const Text('Remove all downloads'),
                    onPressed: _busy
                        ? null
                        : () => _run(() async {
                            if (!await confirm(
                              context,
                              'Delete all downloads?',
                              'Only this profile’s ebook files will be removed.',
                            ))
                              return;
                            if (!mounted) return;
                            await storage.removeAll(id);
                            await library.refresh();
                            await _load();
                          }),
                  ),
                ),
              ),
          ]),
          const SizedBox(height: 20),
          _section(context, 'Local data', Icons.shield_outlined, [
            _row(
              context,
              Icons.info_outline_rounded,
              'Data stays on this device',
              'No cloud sync or account recovery. Uninstalling can remove local data.',
            ),
            _divider(context),
            Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  icon: Icon(
                    Icons.delete_forever_outlined,
                    color: scheme.error,
                  ),
                  label: Text(
                    'Delete profile and data',
                    style: TextStyle(color: scheme.error),
                  ),
                  onPressed: _busy
                      ? null
                      : () => _run(() async {
                          if (!await confirm(
                            context,
                            'Delete this profile permanently?',
                            'This deletes this profile’s library, collections, progress, bookmarks, reading history, goals, badges, settings, and downloaded files. Other profiles are kept.',
                          ))
                            return;
                          if (!mounted) return;
                          await storage.removeAll(id);
                          await profile.deleteActive();
                        }),
                ),
              ),
            ),
          ]),
          const SizedBox(height: 20),
          Center(
            child: Text(
              'BookQuest · 1.0.0+1',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }

  Widget _section(
    BuildContext context,
    String title,
    IconData icon,
    List<Widget> children,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Icon(icon, color: Theme.of(context).colorScheme.primary, size: 21),
          const SizedBox(width: 9),
          Text(
            title,
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Card(
        clipBehavior: Clip.antiAlias,
        child: Column(children: children),
      ),
    ],
  );

  Widget _row(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle, {
    VoidCallback? onTap,
    Widget? trailing,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
      leading: DepthIcon(icon, color: scheme.primary, size: 40),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(subtitle),
      trailing:
          trailing ??
          (onTap == null ? null : const Icon(Icons.chevron_right_rounded)),
      onTap: onTap,
    );
  }

  Widget _divider(BuildContext context) => Divider(
    height: 1,
    indent: 16,
    endIndent: 16,
    color: Theme.of(context).colorScheme.outlineVariant,
  );
}
