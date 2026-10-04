import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:d_una_app/shared/widgets/standard_app_bar.dart';
import '../../../notifications/presentation/providers/notification_settings_provider.dart';

class NotificationSettingsScreen extends ConsumerWidget {
  const NotificationSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settingsAsync = ref.watch(notificationSettingsNotifierProvider);
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: colors.surface,
      appBar: const StandardAppBar(
        title: 'Notificaciones',
      ),
      body: settingsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (settings) {
          return ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            children: [
              // Texto introductorio descriptivo
              Text(
                'Personaliza qué alertas y recordatorios automáticos deseas recibir en tu dispositivo para mantenerte al tanto de la actividad de tus cotizaciones, reportes y órdenes.',
                style: textTheme.bodyMedium?.copyWith(
                  color: colors.onSurface,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 24),

              // Sección: Visor Web y Terceros
              _buildSectionHeader(context, 'Visor web y terceros'),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Cambios de estado por terceros'),
                subtitle: const Text(
                  'Avisarme cuando clientes o proveedores abran, evalúen, aprueben o rechacen documentos.',
                ),
                value: settings.notifyDocumentStatusChanges,
                onChanged: (val) {
                  ref
                      .read(notificationSettingsNotifierProvider.notifier)
                      .updateSettings(
                        settings.copyWith(notifyDocumentStatusChanges: val),
                      );
                },
              ),
              const SizedBox(height: 28),

              // Sección: Documentos por Vencer
              _buildSectionHeader(context, 'Documentos por vencer'),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Recordatorios de vencimiento'),
                subtitle: const Text(
                  'Avisarme de cotizaciones próximas a expirar sin respuesta.',
                ),
                value: settings.notifyExpiringDocuments,
                onChanged: (val) {
                  ref
                      .read(notificationSettingsNotifierProvider.notifier)
                      .updateSettings(
                        settings.copyWith(notifyExpiringDocuments: val),
                      );
                },
              ),
              if (settings.notifyExpiringDocuments) ...[
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.only(bottom: 8.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Anticipación del recordatorio',
                        style: textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: colors.onSurface,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [1, 2, 3].map((days) {
                          final isSelected =
                              settings.expiringDocumentsLeadDays == days;
                          return ChoiceChip(
                            label: Text(
                              '$days ${days == 1 ? "día" : "días"} antes',
                            ),
                            selected: isSelected,
                            visualDensity: VisualDensity.compact,
                            onSelected: (selected) {
                              if (selected) {
                                ref
                                    .read(
                                      notificationSettingsNotifierProvider
                                          .notifier,
                                    )
                                    .updateSettings(
                                      settings.copyWith(
                                        expiringDocumentsLeadDays: days,
                                      ),
                                    );
                              }
                            },
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 28),

              // Sección: Finalización de Documentos
              _buildSectionHeader(context, 'Finalización de documentos'),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Recordar finalizar cotizaciones y órdenes'),
                subtitle: const Text(
                  'Avisarme cuando una cotización u orden aprobada lleve tiempo sin ser finalizada.',
                ),
                value: settings.notifyFinalizationReminders,
                onChanged: (val) {
                  ref
                      .read(notificationSettingsNotifierProvider.notifier)
                      .updateSettings(
                        settings.copyWith(notifyFinalizationReminders: val),
                      );
                },
              ),
              if (settings.notifyFinalizationReminders) ...[
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.only(bottom: 8.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Recordar tras aprobación',
                        style: textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: colors.onSurface,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [1, 3, 5, 7].map((days) {
                          final isSelected =
                              settings.finalizationReminderDays == days;
                          return ChoiceChip(
                            label: Text('$days ${days == 1 ? "día" : "días"}'),
                            selected: isSelected,
                            visualDensity: VisualDensity.compact,
                            onSelected: (selected) {
                              if (selected) {
                                ref
                                    .read(
                                      notificationSettingsNotifierProvider
                                          .notifier,
                                    )
                                    .updateSettings(
                                      settings.copyWith(
                                        finalizationReminderDays: days,
                                      ),
                                    );
                              }
                            },
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Recordar finalizar reportes de servicio'),
                subtitle: const Text(
                  'Avisarme a las 24h tras la fecha de ejecución si aún permanece abierto.',
                ),
                value: settings.notifyReportFinalization,
                onChanged: (val) {
                  ref
                      .read(notificationSettingsNotifierProvider.notifier)
                      .updateSettings(
                        settings.copyWith(notifyReportFinalization: val),
                      );
                },
              ),
              const SizedBox(height: 32),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0, top: 4.0),
      child: Text(
        title,
        style: textTheme.titleSmall?.copyWith(
          color: colors.primary,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
