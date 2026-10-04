import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../data/repositories/supabase_notifications_repository.dart';
import '../../domain/entities/app_notification.dart';
import '../../domain/repositories/notifications_repository.dart';

final notificationsRepositoryProvider = Provider<NotificationsRepository>((ref) {
  return SupabaseNotificationsRepository(Supabase.instance.client);
});

/// Contador en vivo con suscripción Realtime
class UnreadNotificationsCountNotifier extends StateNotifier<int> {
  final NotificationsRepository _repo;
  RealtimeChannel? _channel;

  UnreadNotificationsCountNotifier(this._repo) : super(0) {
    _init();
  }

  Future<void> _init() async {
    try {
      final initialCount = await _repo.getUnreadCount();
      if (mounted) {
        state = initialCount;
      }
      _subscribeRealtime();
    } catch (_) {}
  }

  void _subscribeRealtime() {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;

    _channel = Supabase.instance.client
        .channel('public:notifications_unread_${user.id}_${DateTime.now().millisecondsSinceEpoch}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: user.id,
          ),
          callback: (payload) async {
            try {
              final count = await _repo.getUnreadCount();
              if (mounted) {
                state = count;
              }
            } catch (_) {}
          },
        )
        .subscribe();
  }

  void decrement() {
    if (state > 0) {
      state = state - 1;
    }
  }

  void clear() {
    state = 0;
  }

  @override
  void dispose() {
    _channel?.unsubscribe();
    super.dispose();
  }
}

final unreadNotificationsCountProvider =
    StateNotifierProvider<UnreadNotificationsCountNotifier, int>((ref) {
  final repo = ref.watch(notificationsRepositoryProvider);
  return UnreadNotificationsCountNotifier(repo);
});

/// Filtro actual de la lista de notificaciones ('all', 'unread', 'status', 'reminders', 'profile')
final notificationFilterProvider = StateProvider<String>((ref) => 'all');

/// Listado de notificaciones reactivo con filtros y recarga
final notificationsListProvider =
    FutureProvider.autoDispose<List<AppNotification>>((ref) async {
  final repo = ref.watch(notificationsRepositoryProvider);
  final filter = ref.watch(notificationFilterProvider);

  bool? onlyUnread;
  String? typeFilter;

  if (filter == 'unread') {
    onlyUnread = true;
  }

  final list = await repo.getNotifications(
    limit: 50,
    offset: 0,
    onlyUnread: onlyUnread,
    typeFilter: typeFilter,
  );

  if (filter == 'status') {
    return list.where((n) => n.type.value.contains('status')).toList();
  } else if (filter == 'reminders') {
    return list
        .where(
          (n) =>
              n.type.value.contains('reminder') ||
              n.type.value.contains('expiring'),
        )
        .toList();
  } else if (filter == 'profile') {
    return list.where((n) => n.type.value.contains('profile')).toList();
  }

  return list;
});
