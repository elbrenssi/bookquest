import 'package:flutter/foundation.dart';

import '../models/reading_summary.dart';
import '../repositories/activity_repository.dart';

class ActivityProvider extends ChangeNotifier {
  ActivityProvider(this.repository, this.profileId, this.dailyMinutes);
  final ActivityRepository repository;
  final int profileId;
  int dailyMinutes;
  ReadingSummary summary = const ReadingSummary();
  String? error;
  bool loading = true;
  bool _disposed = false;
  Future<void> refresh() async {
    try {
      summary = await repository.summary(profileId, dailyMinutes: dailyMinutes);
      error = null;
    } catch (_) {
      error = 'Could not load reading activity. Please retry.';
    }
    loading = false;
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
