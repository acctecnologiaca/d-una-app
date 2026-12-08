import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../../../shared/widgets/standard_app_bar.dart';
import '../../../../shared/widgets/app_toast.dart';
import '../../../../shared/widgets/empty_list_state.dart';
import '../../../../shared/widgets/horizontal_filter_bar.dart';
import '../providers/notifications_providers.dart';
import '../widgets/notification_card.dart';

class NotificationsListScreen extends ConsumerWidget {
  const NotificationsListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final notificationsAsync = ref.watch(notificationsListProvider);
    final activeFilter = ref.watch(notificationFilterProvider);

    return Scaffold(
      backgroundColor: colors.surface,
      appBar: StandardAppBar(
        title: 'Notificaciones',
        actions: [
          IconButton(
            tooltip: 'Marcar todas como leídas',
            icon: const Icon(Symbols.done_all),
            onPressed: () async {
              await ref.read(notificationsRepositoryProvider).markAllAsRead();
              ref.read(unreadNotificationsCountProvider.notifier).clear();
              ref.invalidate(notificationsListProvider);
              if (context.mounted) {
                AppToast.success(
                  context,
                  message: 'Todas las notificaciones marcadas como leídas',
                );
              }
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Barra de Filtros con componente oficial HorizontalFilterBar
          HorizontalFilterBar(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            filters: [
              FilterChipData(
                label: 'Todas',
                isActive: activeFilter == 'all',
                onTap: () {
                  ref.read(notificationFilterProvider.notifier).state = 'all';
                },
              ),
              FilterChipData(
                label: 'Sin leer',
                isActive: activeFilter == 'unread',
                onTap: () {
                  ref.read(notificationFilterProvider.notifier).state =
                      'unread';
                },
              ),
              FilterChipData(
                label: 'Cambios de estado',
                isActive: activeFilter == 'status',
                onTap: () {
                  ref.read(notificationFilterProvider.notifier).state =
                      'status';
                },
              ),
              FilterChipData(
                label: 'Recordatorios',
                isActive: activeFilter == 'reminders',
                onTap: () {
                  ref.read(notificationFilterProvider.notifier).state =
                      'reminders';
                },
              ),
              FilterChipData(
                label: 'Verificación',
                isActive: activeFilter == 'profile',
                onTap: () {
                  ref.read(notificationFilterProvider.notifier).state =
                      'profile';
                },
              ),
            ],
          ),
          Divider(
            height: 1,
            color: colors.outlineVariant.withValues(alpha: 0.4),
          ),

          // Lista Reactiva de Notificaciones
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                await ref
                    .read(notificationsRepositoryProvider)
                    .triggerDocumentRemindersCheck();
                ref.invalidate(notificationsListProvider);
              },
              child: notificationsAsync.when(
                loading: () =>
                    const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('Error: $e')),
                data: (notifications) {
                  if (notifications.isEmpty) {
                    return LayoutBuilder(
                      builder: (context, constraints) => SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: constraints.maxHeight,
                          ),
                          child: EmptyListState(
                            icon: Symbols.notifications_off,
                            message: activeFilter == 'all'
                                ? 'No tienes notificaciones por el momento.'
                                : 'No se encontraron notificaciones en esta categoría.',
                          ),
                        ),
                      ),
                    );
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    itemCount: notifications.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      return NotificationCard(
                        notification: notifications[index],
                        onDismissed: () {
                          ref.invalidate(notificationsListProvider);
                        },
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
