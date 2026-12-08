# PDI: Soft Delete Inteligente y Supresión de Recordatorios en Notificaciones

## 1. Análisis y Diagnóstico del Problema

Actualmente, al deslizar una notificación hacia la izquierda en [`NotificationCard`](file:///home/antigravity/acctecnologiaca/d-una-app/lib/features/notifications/presentation/widgets/notification_card.dart#L25-L43), la notificación desaparece temporalmente pero reaparece al hacer *pull-to-refresh* por dos causas combinadas:

1. **Hard Delete vs. Regeneración en Pull-to-Refresh:** [`SupabaseNotificationsRepository.deleteNotification`](file:///home/antigravity/acctecnologiaca/d-una-app/lib/features/notifications/data/repositories/supabase_notifications_repository.dart#L72-L74) elimina físicamente el registro de `public.notifications`. Cuando el usuario hace *pull-to-refresh* en [`NotificationsListScreen`](file:///home/antigravity/acctecnologiaca/d-una-app/lib/features/notifications/presentation/screens/notifications_list_screen.dart#L96-L102), se invoca `check_and_generate_document_reminders`, cuya cláusula `IF NOT EXISTS` ya no encuentra la fila eliminada y vuelve a insertarla de inmediato.
2. **Condición de carrera en Flutter:** En [`NotificationCard`](file:///home/antigravity/acctecnologiaca/d-una-app/lib/features/notifications/presentation/widgets/notification_card.dart#L37-L43), `deleteNotification` se ejecuta sin `await` antes de llamar a `onDismissed?.call()` (`ref.invalidate(notificationsListProvider)`), provocando que el listado pueda recargarse antes de completarse la operación en Supabase.

---

## 2. Comportamiento Objetivo

1. **Soft Delete por defecto:**
   - Al deslizar cualquier notificación a la izquierda, se realiza un borrado lógico (`deleted_at = NOW()`) y se marca como leída (`is_read = true`, `read_at = COALESCE(read_at, NOW())`).
   - Las consultas de listado (`getNotifications`) y conteo (`getUnreadCount`) filtran exclusivamente filas con `deleted_at IS NULL`.
   - Los triggers de cambio de estado (`quote_status`, `supplier_order_status`) y verificación de perfil (`profile_verified`, `profile_rejected`) se ocultan definitivamente al descartarse.
2. **Recordatorios con ventana de enfriamiento y decisión en la 2da+ ocurrencia:**
   - Tipos de recordatorio cubiertos: `expiring_quote` (enfriamiento 3 días), `quote_finalization_reminder` (7 días), `supplier_order_finalization_reminder` (7 días) y `report_finalization_reminder` (5 días).
   - **1ra ocurrencia (`occurrence_number == 1`):** Al deslizar a la izquierda, se aplica soft delete directo sin diálogo. La ventana de enfriamiento impide su regeneración inmediata al refrescar. Si pasado ese tiempo el documento continúa en un estatus notificable, se genera una 2da ocurrencia (`occurrence_number == 2`).
   - **2da ocurrencia en adelante (`occurrence_number >= 2`):** Al deslizar a la izquierda, `Dismissible.confirmDismiss` muestra el componente oficial [`CustomDialog.vertical`](file:///home/antigravity/acctecnologiaca/d-una-app/lib/shared/widgets/custom_dialog.dart#L71-L90) preguntando al usuario qué desea hacer:
     - **Mantener recordatorio (recordar después):** Soft delete normal (`suppress_future_reminders = false`). Volverá a notificarse tras la ventana de enfriamiento mientras el documento no cambie a un estatus no notificable.
     - **Descartar definitivamente:** Soft delete + `suppress_future_reminders = true`. El RPC `check_and_generate_document_reminders` bloqueará futuras inserciones de ese mismo `type` para ese documento específico (`document_id`), sin afectar otros tipos de recordatorio sobre el mismo documento (p. ej., silenciar `expiring_quote` de una cotización no impide recibir `quote_finalization_reminder` si luego es aprobada).
     - **Cancelar:** Cancela el descarte (`confirmDismiss` retorna `false`) y la tarjeta regresa a su posición.
3. **Pull-to-Refresh en lista vacía:** Se envuelve `EmptyListState` dentro de un scrollable con `AlwaysScrollableScrollPhysics` para que el *pull-to-refresh* funcione también cuando no hay notificaciones visibles.

---

## 3. Schema Mapping y What is Preserved

### Schema Mapping (`public.notifications`)

| Columna | Tipo | Default | Propósito |
| :--- | :--- | :--- | :--- |
| `deleted_at` *(nueva)* | `TIMESTAMPTZ` | `NULL` | Marca de tiempo de borrado lógico (oculta la notificación en la app sin perder historial de enfriamiento). |
| `suppress_future_reminders` *(nueva)* | `BOOLEAN NOT NULL` | `false` | Si es `true`, impide generar nuevos recordatorios del mismo `type` para el mismo documento. |
| `occurrence_number` *(nueva)* | `INTEGER NOT NULL` | `1` | Número secuencial de aparición del recordatorio para `(user_id, type, document_id)`. |

### What is Preserved (Lógica que permanece intacta)

- Las políticas RLS existentes en `public.notifications` (`SELECT`, `UPDATE`, `DELETE` restringidas a `auth.uid() = user_id`), ya que el soft delete utiliza `UPDATE` autenticado.
- Los triggers `tr_quote_status_notification`, `tr_supplier_order_status_notification` y `tr_profile_verification_notification`.
- El trigger `tr_push_notification_on_insert` en [`20261005000000_add_push_notification_trigger.sql`](file:///home/antigravity/acctecnologiaca/d-una-app/supabase/migrations/20261005000000_add_push_notification_trigger.sql#L35-L38): al hacer `UPDATE` para soft delete no se disparan notificaciones push, y al bloquear inserciones suprimidas tampoco se disparan pushes innecesarios.
- Las ventanas de enfriamiento existentes en `check_and_generate_document_reminders` (3 días para `expiring_quote`, 7 días para finalización de cotizaciones/órdenes, 5 días para finalización de reportes) y las preferencias en `user_notification_settings`.
- La suscripción Realtime de [`UnreadNotificationsCountNotifier`](file:///home/antigravity/acctecnologiaca/d-una-app/lib/features/notifications/presentation/providers/notifications_providers.dart#L30-L55) y la navegación/WhatsApp sheet de [`NotificationCard`](file:///home/antigravity/acctecnologiaca/d-una-app/lib/features/notifications/presentation/widgets/notification_card.dart#L129-L193).

---

## 4. Plan de Implementación por Fases

### Fase 1: Migración SQL en Supabase (Esquema + RPC `check_and_generate_document_reminders`)

Crear el archivo de migración [`supabase/migrations/20261126000000_notifications_soft_delete_and_suppression.sql`](file:///home/antigravity/acctecnologiaca/d-una-app/supabase/migrations/20261126000000_notifications_soft_delete_and_suppression.sql):

1. **Alterar `public.notifications`:**
   - Añadir columnas `deleted_at TIMESTAMPTZ DEFAULT NULL`, `suppress_future_reminders BOOLEAN NOT NULL DEFAULT false`, `occurrence_number INTEGER NOT NULL DEFAULT 1`.
   - Crear índice parcial para consultas rápidas de bandeja activa:
     `CREATE INDEX IF NOT EXISTS idx_notifications_user_active ON public.notifications(user_id, created_at DESC) WHERE deleted_at IS NULL;`
   - Crear índice de apoyo para búsqueda de supresiones/ocurrencias por tipo:
     `CREATE INDEX IF NOT EXISTS idx_notifications_user_type_created ON public.notifications(user_id, type, created_at DESC);`
2. **Reemplazar atómicamente `public.check_and_generate_document_reminders(p_user_id UUID)`:**
   - Ejecutar `DROP FUNCTION IF EXISTS public.check_and_generate_document_reminders(UUID);` antes de `CREATE OR REPLACE FUNCTION`.
   - Para cada uno de los 4 bloques de recordatorio (`expiring_quote` con clave `quote_id`, `quote_finalization_reminder` con clave `quote_id`, `supplier_order_finalization_reminder` con clave `order_id`, `report_finalization_reminder` con clave `report_id`):
     1. Verificar supresión permanente (sin filtrar `deleted_at IS NULL`):
        ```sql
        IF NOT EXISTS (
            SELECT 1 FROM public.notifications
            WHERE user_id = p_user_id
              AND type = '<tipo>'
              AND (data->>'<doc_key>') = v_doc.id::TEXT
              AND (
                  suppress_future_reminders = true
                  OR created_at >= NOW() - INTERVAL '<N> days'
              )
        ) THEN
        ```
     2. Calcular el número de ocurrencia antes de insertar:
        ```sql
        SELECT COUNT(*) + 1 INTO v_occurrence
        FROM public.notifications
        WHERE user_id = p_user_id
          AND type = '<tipo>'
          AND (data->>'<doc_key>') = v_doc.id::TEXT;
        ```
     3. Insertar incluyendo `occurrence_number = v_occurrence`.
   - Mantener `GRANT EXECUTE ON FUNCTION public.check_and_generate_document_reminders(UUID) TO authenticated, service_role;`.

> [!NOTE]
> El uso de `(data->>'<doc_key>') = v_doc.id::TEXT` evita errores de casteo a `UUID` si alguna fila histórica carece de la clave esperada.

---

### Fase 2: Dominio y Capa de Datos en Flutter

1. **Entidad [`AppNotification`](file:///home/antigravity/acctecnologiaca/d-una-app/lib/features/notifications/domain/entities/app_notification.dart):**
   - Agregar propiedades:
     - `final DateTime? deletedAt;`
     - `final bool suppressFutureReminders;` (default `false`)
     - `final int occurrenceNumber;` (default `1`)
   - Agregar getter booleano `isReminder` (o en [`NotificationType`](file:///home/antigravity/acctecnologiaca/d-una-app/lib/features/notifications/domain/entities/notification_type.dart)):
     ```dart
     bool get isReminder =>
         type == NotificationType.expiringQuote ||
         type == NotificationType.quoteFinalizationReminder ||
         type == NotificationType.supplierOrderFinalizationReminder ||
         type == NotificationType.reportFinalizationReminder;
     ```
2. **Modelo [`AppNotificationModel`](file:///home/antigravity/acctecnologiaca/d-una-app/lib/features/notifications/data/models/app_notification_model.dart):**
   - Mapear en `fromJson` y `toJson`:
     - `deletedAt: json['deleted_at'] != null ? DateTime.parse(json['deleted_at'] as String) : null`
     - `suppressFutureReminders: json['suppress_future_reminders'] as bool? ?? false`
     - `occurrenceNumber: json['occurrence_number'] as int? ?? 1`
3. **Contrato [`NotificationsRepository`](file:///home/antigravity/acctecnologiaca/d-una-app/lib/features/notifications/domain/repositories/notifications_repository.dart):**
   - Actualizar firma de `deleteNotification`:
     ```dart
     Future<void> deleteNotification(
       String notificationId, {
       bool suppressFuture = false,
     });
     ```
4. **Implementación [`SupabaseNotificationsRepository`](file:///home/antigravity/acctecnologiaca/d-una-app/lib/features/notifications/data/repositories/supabase_notifications_repository.dart):**
   - En `getNotifications` (líneas 26-29): añadir `.isFilter('deleted_at', null)`.
   - En `getUnreadCount` (líneas 47-51): añadir `.isFilter('deleted_at', null)`.
   - En `markAllAsRead` (líneas 65-68): añadir `.isFilter('deleted_at', null)` para no tocar registros descartados.
   - En `deleteNotification` (líneas 72-74): reemplazar `.delete()` por soft delete mediante `UPDATE`:
     ```dart
     @override
     Future<void> deleteNotification(
       String notificationId, {
       bool suppressFuture = false,
     }) async {
       final nowIso = DateTime.now().toIso8601String();
       final payload = <String, dynamic>{
         'deleted_at': nowIso,
         'is_read': true,
         'read_at': nowIso,
       };
       if (suppressFuture) {
         payload['suppress_future_reminders'] = true;
       }
       await _client
           .from('notifications')
           .update(payload)
           .eq('id', notificationId)
           .eq('user_id', _currentUserId);
     }
     ```

---

### Fase 3: Capa de Presentación (UI y Manejo Seguro de Descarte)

1. **Componente [`NotificationCard`](file:///home/antigravity/acctecnologiaca/d-una-app/lib/features/notifications/presentation/widgets/notification_card.dart):**
   - Definir enum privado en el archivo:
     ```dart
     enum _ReminderDismissAction { keepReminder, suppressPermanently }
     ```
   - Implementar `confirmDismiss` en el `Dismissible` (en lugar de ejecutar la llamada sin `await` en `onDismissed`):
     - Si `notification.isReminder && notification.occurrenceNumber >= 2`:
       - Mostrar [`CustomDialog.vertical`](file:///home/antigravity/acctecnologiaca/d-una-app/lib/shared/widgets/custom_dialog.dart#L71-L90) mediante `CustomDialog.show<_ReminderDismissAction>`:
         - `icon`: `Symbols.notifications_paused`
         - `title`: `'¿Qué deseas hacer con este recordatorio?'`
         - `contentText`: `'Es la vez #${notification.occurrenceNumber} que recibes este aviso. Puedes mantenerlo para recibir otro recordatorio más adelante o descartarlo definitivamente para este documento.'`
         - `actions`:
           1. `FilledButton` (`'Mantener recordatorio'`) → `Navigator.of(dialogContext).pop(_ReminderDismissAction.keepReminder)`
           2. `OutlinedButton` con color de error (`colors.error`) (`'Descartar definitivamente'`) → `Navigator.of(dialogContext).pop(_ReminderDismissAction.suppressPermanently)`
           3. `TextButton` (`'Cancelar'`) → `Navigator.of(dialogContext).pop(null)`
       - Si el resultado es `null`, retornar `false` (cancela el deslizamiento).
     - En caso de confirmar (o si es 1ra ocurrencia / no es recordatorio):
       - Ejecutar `await ref.read(notificationsRepositoryProvider).deleteNotification(notification.id, suppressFuture: action == _ReminderDismissAction.suppressPermanently);` dentro de `try/catch`.
       - Si ocurre un error: si `context.mounted`, mostrar `AppToast.error(context, message: 'No se pudo descartar la notificación')` y retornar `false`.
       - Si tiene éxito: retornar `true`.
   - En `onDismissed`:
     - Si `!notification.isRead`, decrementar `unreadNotificationsCountProvider.notifier`.
     - Llamar `onDismissed?.call()` (ahora seguro porque el `UPDATE` en Supabase ya finalizó).
     - Si se eligió `_ReminderDismissAction.suppressPermanently` (opcional guardar `bool suppressed` en estado local antes de `onDismissed`), mostrar feedback breve con `AppToast.info` o `AppToast.success` (`'Recordatorio descartado definitivamente para este documento'`).
2. **Pantalla [`NotificationsListScreen`](file:///home/antigravity/acctecnologiaca/d-una-app/lib/features/notifications/presentation/screens/notifications_list_screen.dart):**
   - Envolver [`EmptyListState`](file:///home/antigravity/acctecnologiaca/d-una-app/lib/shared/widgets/empty_list_state.dart) (líneas 108-115) en `LayoutBuilder` + `SingleChildScrollView(physics: const AlwaysScrollableScrollPhysics())` con `ConstrainedBox(constraints: BoxConstraints(minHeight: constraints.maxHeight))` para permitir *pull-to-refresh* cuando la lista está vacía.

---

## 5. Plan de Verificación (Regresiones y Flujos)

1. **Análisis estático:**
   - Ejecutar `flutter analyze` sobre los archivos modificados de `lib/features/notifications/`.
2. **Pruebas funcionales en SQL / Supabase:**
   - Verificar que `SELECT pg_get_function_arguments(oid) FROM pg_proc WHERE proname = 'check_and_generate_document_reminders';` retorne exactamente una firma (`p_user_id uuid`).
   - Verificar migración de columnas en `public.notifications` (`deleted_at`, `suppress_future_reminders`, `occurrence_number`).
3. **Pruebas End-to-End en la App:**
   - **Caso 1 (Notificación de estado):** Deslizar a la izquierda → desaparece → hacer *pull-to-refresh* → NO reaparece y el badge disminuye en 1 si no estaba leída.
   - **Caso 2 (1ra ocurrencia de recordatorio):** Deslizar a la izquierda → se oculta sin preguntar → hacer *pull-to-refresh* inmediato → NO reaparece (respetando la ventana de 3/5/7 días).
   - **Caso 3 (2da+ ocurrencia de recordatorio):** Con `occurrence_number >= 2`, deslizar a la izquierda → aparece `CustomDialog.vertical`:
     - Al pulsar **Cancelar**: la tarjeta vuelve a su sitio y sigue en BD.
     - Al pulsar **Mantener recordatorio**: desaparece, no reaparece en refresh inmediato, pero volverá a generarse tras la ventana de enfriamiento si el documento sigue pendiente.
     - Al pulsar **Descartar definitivamente**: desaparece y, aunque expire la ventana de enfriamiento y el documento siga en el mismo estatus, `check_and_generate_document_reminders` NO vuelve a crear ese tipo de recordatorio para ese documento.
   - **Caso 4 (Lista vacía):** Hacer *pull-to-refresh* sobre el estado vacío y confirmar que el indicador se activa correctamente.
