import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../shared/widgets/action_helpers.dart';
import '../providers/profile_provider.dart';

class ProfilesScreen extends StatefulWidget {
  const ProfilesScreen({super.key});
  @override
  State<ProfilesScreen> createState() => _ProfilesScreenState();
}

class _ProfilesScreenState extends State<ProfilesScreen> {
  bool _busy = false;
  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    await perform(context, action);
    if (mounted) {
      setState(() => _busy = false);
    }
  }

  Future<void> _selectProfile(int id) async {
    final profiles = context.read<ProfileProvider>();
    if (profiles.active?.id == id) {
      Navigator.popUntil(context, (route) => route.isFirst);
    } else {
      await profiles.select(id);
    }
  }

  Future<void> _openSavedProfiles() async {
    final profiles = context.read<ProfileProvider>();
    await profiles.initialize();
    if (!mounted || profiles.error != null) {
      return;
    }
    if (profiles.profiles.isEmpty) {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('No saved profiles on this device'),
          content: const Text(
            'This installation has no saved profiles. If you used BookQuest on another emulator or phone, '
            'open it on that same device. Creating a profile with the same name does not restore a library from another installation.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        ),
      );
      return;
    }
    final id = await showModalBottomSheet<int>(
      context: context,
      builder: (context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .7,
          ),
          child: ListView(
            shrinkWrap: true,
            children: [
              const ListTile(title: Text('Open saved profile')),
              for (final profile in profiles.profiles)
                ListTile(
                  leading: const Icon(Icons.person_outline),
                  title: Text(profile.name),
                  subtitle: Text(
                    '${profile.savedBookCount} saved books · Profile #${profile.id}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.pop(context, profile.id),
                ),
            ],
          ),
        ),
      ),
    );
    if (id != null && mounted) {
      await _selectProfile(id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profiles = context.watch<ProfileProvider>();
    if (profiles.loading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Opening your profile')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (profiles.error != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Could not load local profiles')),
        body: EmptyState(
          profiles.error!,
          action: FilledButton(
            onPressed: profiles.initialize,
            child: const Text('Retry'),
          ),
        ),
      );
    }
    final firstProfile = profiles.profiles.isEmpty;
    return Scaffold(
      appBar: AppBar(title: const Text('Local profiles')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Icon(
                Icons.auto_stories_rounded,
                size: 64,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 24),
              Text(
                firstProfile ? 'Your next chapter starts here' : 'Welcome back',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 12),
              Text(
                firstProfile
                    ? 'Create a profile on this device to keep your books, goals, and reading activity together. '
                          'Profiles are local, not password-protected accounts. Anyone with access to this app can select them.'
                    : 'Select your saved profile to continue. You do not need to create another one. '
                          'Local profiles are not password-protected accounts.',
              ),
              const SizedBox(height: 24),
              if (_busy) const LinearProgressIndicator(),
              FilledButton.icon(
                onPressed: _busy ? null : () => _run(_openSavedProfiles),
                icon: const Icon(Icons.login),
                label: const Text('Open saved profile'),
              ),
              const SizedBox(height: 16),
              for (final profile in profiles.profiles)
                Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      child: Text(profile.name.substring(0, 1).toUpperCase()),
                    ),
                    title: Text(profile.name),
                    subtitle: Text(
                      profiles.active?.id == profile.id
                          ? '${profile.savedBookCount} saved books · Profile #${profile.id} · Current'
                          : '${profile.savedBookCount} saved books · Profile #${profile.id}',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _busy
                        ? null
                        : () => _run(() => _selectProfile(profile.id)),
                  ),
                ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : () async {
                        final name = await askText(
                          context,
                          'Create local profile',
                        );
                        if (name != null && mounted) {
                          await _run(() => profiles.create(name));
                        }
                      },
                icon: const Icon(Icons.person_add_alt_1),
                label: Text(
                  firstProfile ? 'Create profile' : 'Create another profile',
                ),
              ),
              if (profiles.active != null)
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => _run(() => profiles.select(null)),
                  child: const Text('Log out of local profile'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
