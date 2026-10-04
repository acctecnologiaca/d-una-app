import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/notification_settings.dart';
import 'notifications_providers.dart';

class NotificationSettingsNotifier extends AsyncNotifier<NotificationSettings> {
  @override
  Future<NotificationSettings> build() async {
    final repo = ref.watch(notificationsRepositoryProvider);
    return repo.getSettings();
  }

  Future<void> updateSettings(NotificationSettings newSettings) async {
    state = AsyncData(newSettings);
    try {
      final repo = ref.read(notificationsRepositoryProvider);
      await repo.updateSettings(newSettings);
    } catch (e, st) {
      state = AsyncError(e, st);
    }
  }
}

final notificationSettingsNotifierProvider =
    AsyncNotifierProvider<NotificationSettingsNotifier, NotificationSettings>(() {
  return NotificationSettingsNotifier();
});
