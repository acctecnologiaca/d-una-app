import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../domain/entities/app_notification.dart';
import '../providers/notifications_providers.dart';
import 'send_reminder_whatsapp_sheet.dart';

class NotificationCard extends ConsumerWidget {
  final AppNotification notification;
  final VoidCallback? onDismissed;

  const NotificationCard({
    super.key,
    required this.notification,
    this.onDismissed,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Dismissible(
      key: Key(notification.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: colors.errorContainer,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Icon(Icons.delete_outline, color: colors.onErrorContainer),
      ),
      onDismissed: (_) {
        ref.read(notificationsRepositoryProvider).deleteNotification(notification.id);
        if (!notification.isRead) {
          ref.read(unreadNotificationsCountProvider.notifier).decrement();
        }
        onDismissed?.call();
      },
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          if (!notification.isRead) {
            ref.read(notificationsRepositoryProvider).markAsRead(notification.id);
            ref.read(unreadNotificationsCountProvider.notifier).decrement();
          }
          final route = notification.data['route'] as String?;
          if (route != null && route.isNotEmpty) {
            context.push(route);
          }
        },
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: notification.isRead
                ? colors.surfaceContainerLow
                : colors.primaryContainer.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: notification.isRead
                  ? colors.outlineVariant.withValues(alpha: 0.5)
                  : colors.primary.withValues(alpha: 0.35),
              width: notification.isRead ? 1.0 : 1.5,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Fila superior: Icono Oficial, Título, Tiempo e Indicador Nuevo
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Image.asset(
                    notification.statusIconAsset,
                    width: 28,
                    height: 28,
                    errorBuilder: (_, _, _) =>
                        const Icon(Icons.notifications, size: 28),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      notification.title,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: notification.isRead
                            ? FontWeight.w600
                            : FontWeight.bold,
                        color: colors.onSurface,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _formatTime(notification.createdAt),
                    style: textTheme.labelSmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  if (!notification.isRead) ...[
                    const SizedBox(width: 6),
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: colors.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),

              // Mensaje descriptivo
              Text(
                notification.message,
                style: textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),

              // Botón de Acción Especial: WhatsApp para recordatorios de vencimiento
              if (notification.isActionableWhatsApp) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonalIcon(
                    icon: const Icon(Icons.chat, size: 18),
                    label: const Text('Recordar por WhatsApp (1 crédito)'),
                    style: FilledButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    onPressed: () {
                      showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        useSafeArea: true,
                        backgroundColor: Colors.transparent,
                        builder: (_) => SendReminderWhatsAppSheet(
                          notification: notification,
                        ),
                      );
                    },
                  ),
                ),
              ] else if (notification.data['route'] != null) ...[
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                    ),
                    icon: const Icon(Icons.arrow_forward, size: 16),
                    label: const Text('Ver detalle'),
                    onPressed: () {
                      if (!notification.isRead) {
                        ref
                            .read(notificationsRepositoryProvider)
                            .markAsRead(notification.id);
                        ref
                            .read(unreadNotificationsCountProvider.notifier)
                            .decrement();
                      }
                      context.push(notification.data['route'] as String);
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _formatTime(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 60) {
      return diff.inMinutes <= 1 ? 'Ahora' : 'Hace ${diff.inMinutes} m';
    } else if (diff.inHours < 24) {
      return 'Hace ${diff.inHours} h';
    } else if (diff.inDays < 7) {
      return 'Hace ${diff.inDays} d';
    }
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
  }
}
