import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../notifications/presentation/providers/notification_settings_provider.dart';

class NotificationSettingsScreen extends ConsumerWidget {
  const NotificationSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settingsAsync = ref.watch(notificationSettingsNotifierProvider);
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notificaciones'),
      ),
      body: settingsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (settings) {
          return ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            children: [
              // Sección: Visor Web y Terceros
              _buildSectionHeader(context, 'VISOR WEB Y TERCEROS'),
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
              const Divider(height: 32),

              // Sección: Documentos por Vencer
              _buildSectionHeader(context, 'DOCUMENTOS POR VENCER'),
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
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Anticipación del recordatorio'),
                  subtitle: Text(
                    '${settings.expiringDocumentsLeadDays} día(s) antes del vencimiento',
                  ),
                  trailing: DropdownButton<int>(
                    value: settings.expiringDocumentsLeadDays,
                    underline: const SizedBox.shrink(),
                    items: const [
                      DropdownMenuItem(value: 1, child: Text('1 día antes')),
                      DropdownMenuItem(value: 2, child: Text('2 días antes')),
                      DropdownMenuItem(value: 3, child: Text('3 días antes')),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        ref
                            .read(notificationSettingsNotifierProvider.notifier)
                            .updateSettings(
                              settings.copyWith(
                                expiringDocumentsLeadDays: val,
                              ),
                            );
                      }
                    },
                  ),
                ),
              ],
              const Divider(height: 32),

              // Sección: Finalización de Documentos
              _buildSectionHeader(context, 'FINALIZACIÓN DE DOCUMENTOS'),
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
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Recordar tras aprobación'),
                  subtitle: Text(
                    '${settings.finalizationReminderDays} días después de ser aprobada',
                  ),
                  trailing: DropdownButton<int>(
                    value: settings.finalizationReminderDays,
                    underline: const SizedBox.shrink(),
                    items: const [
                      DropdownMenuItem(value: 1, child: Text('1 día')),
                      DropdownMenuItem(value: 3, child: Text('3 días')),
                      DropdownMenuItem(value: 5, child: Text('5 días')),
                      DropdownMenuItem(value: 7, child: Text('7 días')),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        ref
                            .read(notificationSettingsNotifierProvider.notifier)
                            .updateSettings(
                              settings.copyWith(
                                finalizationReminderDays: val,
                              ),
                            );
                      }
                    },
                  ),
                ),
              ],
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
              const Divider(height: 32),

              // Aviso Informativo de Seguridad
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHighest.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline,
                      size: 20,
                      color: colors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Las notificaciones de verificación de perfil y seguridad siempre se mantienen activas para proteger tu cuenta.',
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0, top: 4.0),
      child: Text(
        title,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: colors.primary,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5,
            ),
      ),
    );
  }
}
