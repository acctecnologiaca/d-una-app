-- ==============================================================================
-- Migración: Trigger automático para despacho de Push Notifications vía Edge Function
-- Archivo: 20261005000000_add_push_notification_trigger.sql
-- ==============================================================================

-- 1. Habilitar extensión pg_net para llamadas HTTP asíncronas no bloqueantes
CREATE EXTENSION IF NOT EXISTS pg_net WITH SCHEMA extensions;

-- 2. Función que despacha el payload de la nueva notificación a la Edge Function
CREATE OR REPLACE FUNCTION public.tr_fn_send_push_notification()
RETURNS TRIGGER AS $$
DECLARE
    v_url TEXT := 'https://fdkswvzrozijbizdthge.supabase.co/functions/v1/send_push_notification';
    v_anon_key TEXT := 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImZka3N3dnpyb3ppamJpemR0aGdlIiwicm9sZSI6ImFub24iLCJpYXQiOjE3Njc0NzQ2MzMsImV4cCI6MjA4MzA1MDYzM30.ZENEwSy2E8iSHuy4Y4uTd7CBd32iaE-tJmSww6cw0TY';
BEGIN
    -- Ejecución segura y asíncrona mediante pg_net
    PERFORM net.http_post(
        url := v_url,
        headers := jsonb_build_object(
            'Content-Type', 'application/json',
            'Authorization', 'Bearer ' || v_anon_key
        ),
        body := jsonb_build_object('record', row_to_json(NEW))
    );
    RETURN NEW;
EXCEPTION WHEN OTHERS THEN
    -- Resiliencia total: si la red falla o la función no responde, no interrumpir la inserción
    RAISE WARNING 'Error invoking send_push_notification via pg_net: %', SQLERRM;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 3. Trigger sobre public.notifications tras cada inserción
DROP TRIGGER IF EXISTS tr_push_notification_on_insert ON public.notifications;
CREATE TRIGGER tr_push_notification_on_insert
    AFTER INSERT ON public.notifications
    FOR EACH ROW
    EXECUTE FUNCTION public.tr_fn_send_push_notification();
