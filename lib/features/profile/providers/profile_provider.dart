import 'package:flutter/foundation.dart';

import '../models/local_profile.dart';
import '../repositories/profile_repository.dart';

class ProfileProvider extends ChangeNotifier {
  ProfileProvider(this.repository);
  final ProfileRepository repository;
  List<LocalProfile> profiles = [];
  LocalProfile? active;
  Map<String, String> preferences = {};
  bool loading = true;
  String? error;
  int _generation = 0;

  bool _disposed = false;
  int _loadGeneration = 0;
  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  Future<void> initialize() async {
    final request = ++_loadGeneration;
    loading = true;
    error = null;
    _notify();
    try {
      final available = await repository.all();
      final id = await repository.activeId();
      final selected = available.where((p) => p.id == id).firstOrNull;
      final settings = selected == null
          ? <String, String>{}
          : await repository.settings(selected.id);
      if (_disposed || request != _loadGeneration) {
        return;
      }
      profiles = available;
      active = selected;
      preferences = settings;
    } catch (_) {
      if (_disposed || request != _loadGeneration) {
        return;
      }
      error = 'Could not open local data. Your database has been kept. Retry after checking device storage.';
    }
    if (!_disposed && request == _loadGeneration) {
      loading = false;
      _notify();
    }
  }

  Future<void> create(String name) async {
    await repository.create(name);
    await initialize();
  }

  Future<void> select(int? id) async {
    _generation++;
    await repository.select(id);
    await initialize();
  }

  Future<void> rename(String name) async {
    await repository.rename(active!.id, name);
    await initialize();
  }

  Future<void> deleteActive() async {
    _generation++;
    await repository.delete(active!.id);
    await initialize();
  }

  Future<void> setPreference(String key, String value) async {
    final id = active!.id;
    final generation = _generation;
    await repository.setSetting(id, key, value);
    if (active?.id == id && generation == _generation) {
      preferences = {...preferences, key: value};
      _notify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _loadGeneration++;
    super.dispose();
  }
}
