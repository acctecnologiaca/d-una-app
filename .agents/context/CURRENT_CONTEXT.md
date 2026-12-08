# Current Context — D'Una App

> **Última actualización:** 2026-12-08
> **Propósito:** Mantener continuidad entre sesiones (PC local ↔ Antigravity Cloud) vía GitHub.

## Estado Actual del Proyecto
- **Último cambio implementado (pendiente aplicar migración SQL en Supabase):**
  - **Soft Delete Inteligente y Supresión de Recordatorios en Notificaciones:**
    - Migración creada en `supabase/migrations/20261126000000_notifications_soft_delete_and_suppression.sql` (añade `deleted_at`, `suppress_future_reminders`, `occurrence_number` a `public.notifications`, índices de optimización y actualiza RPC `check_and_generate_document_reminders`).
    - Dominio y datos actualizados en `lib/features/notifications/` (`NotificationType.isReminder`, `AppNotification`, `AppNotificationModel`, `NotificationsRepository`, `SupabaseNotificationsRepository` con `.isFilter('deleted_at', null)` y soft delete vía `UPDATE`).
    - UI actualizada en `NotificationCard` (`confirmDismiss` asíncrono sin condición de carrera y `CustomDialog.vertical` a partir de la 2da ocurrencia de recordatorios) y `NotificationsListScreen` (estado vacío con scroll para permitir *pull-to-refresh*).
    - `flutter analyze` sin errores en los archivos modificados.
- **Hitos previos completados:**
  - Sistema de notificaciones y Push Notifications (FCM + Supabase Edge Function `send_push_notification`).
  - Monitoreo de conectividad y soporte offline.
  - Reportes de servicio, notas de entrega y fusión (merge) de órdenes a proveedores con reservaciones de inventario.

## Decisiones Técnicas Vigentes
- Seguir estrictamente el protocolo PDI (Fase 1 planificación / Fase 2 ejecución secuencial) definido en `.agents/rules/user-interaction-protocol.md`.
- Descarte de notificaciones: soft delete + ventana de enfriamiento (3/5/7 días). A partir de la 2da ocurrencia (`occurrence_number >= 2`) de un recordatorio, preguntar si desea mantenerlo o descartarlo definitivamente para ese `(tipo, documento)`.
- No guardar credenciales, tokens ni datos sensibles de clientes en `.agents/context/`.

## Pendientes / Próximos Pasos
1. **Aplicar migración SQL en Supabase:** Ejecutar `supabase/migrations/20261126000000_notifications_soft_delete_and_suppression.sql` en el proyecto de Supabase (vía MCP de Supabase en el nuevo chat o SQL Editor).
2. **Pruebas End-to-End en la App:** Verificar descarte en 1ra ocurrencia, *pull-to-refresh* sin regeneración inmediata, diálogo en 2da+ ocurrencia y *pull-to-refresh* en estado vacío.
