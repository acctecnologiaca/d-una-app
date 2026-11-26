# Current Context — D'Una App

> **Última actualización:** 2026-11-26
> **Propósito:** Mantener continuidad entre sesiones (PC local ↔ Antigravity Cloud) vía GitHub.

## Estado Actual del Proyecto
- **Último hito completado (03–04 Oct 2026):** Sistema completo de notificaciones y Push Notifications (FCM + Supabase Edge Function `send_push_notification`, triggers SQL, pantalla de notificaciones, configuración de notificaciones, badge en navegación y recordatorios por WhatsApp).
- **Hitos previos recientes (25–28 Sep 2026):**
  - Monitoreo de conectividad y soporte offline (`network_connectivity_service`, `reconnection_sync_service`, `friendly_error_widget`).
  - Reportes de servicio (seriales, fechas de fin, PDF y visor web `report.html`), notas de entrega y fusión (merge) de órdenes a proveedores con reservaciones de inventario.

## Cambios Recientes en Configuración de Agentes
- Se eliminó la regla **Quota Control / Resource Control** de `.agents/rules/user-interaction-protocol.md`.
- Se implementó el sistema de continuidad de sesiones en `.agents/context/` junto con la regla `.agents/rules/session-continuity.md`.

## Decisiones Técnicas Vigentes
- Seguir estrictamente el protocolo PDI (Fase 1 planificación / Fase 2 ejecución secuencial) definido en `.agents/rules/user-interaction-protocol.md`.
- No guardar credenciales, tokens ni datos sensibles de clientes en `.agents/context/`.

## Pendientes / Próximos Pasos
- Hacer commit y push de los cambios actuales (`.agents/rules/` y `.agents/context/`) cuando el usuario lo indique.
- Definir el próximo requerimiento o funcionalidad a desarrollar.
