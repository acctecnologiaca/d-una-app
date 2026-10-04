import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../features/notifications/presentation/providers/notifications_providers.dart';

class NotificationBadgeIcon extends ConsumerWidget {
  const NotificationBadgeIcon({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unreadCount = ref.watch(unreadNotificationsCountProvider);
    final colors = Theme.of(context).colorScheme;

    return IconButton(
      tooltip: 'Notificaciones',
      icon: Badge(
        isLabelVisible: unreadCount > 0,
        label: Text(
          unreadCount > 99 ? '99+' : '$unreadCount',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: colors.error,
        textColor: colors.onError,
        child: Icon(
          unreadCount > 0 ? Symbols.notifications_active : Symbols.notifications,
          color: unreadCount > 0 ? colors.primary : colors.onSurfaceVariant,
        ),
      ),
      onPressed: () {
        context.push('/notifications');
      },
    );
  }
}
