-- ==============================================================================
-- Migración: Módulo de Notificaciones (In-App y Push FCM)
-- 1. Tabla de Preferencias de Notificaciones (user_notification_settings)
-- 2. Tabla de Tokens Push FCM (user_fcm_tokens)
-- 3. Tabla Principal de Notificaciones (notifications)
-- 4. Triggers de cambio de estado en Cotizaciones, Órdenes y Verificación de Perfil
-- 5. Función RPC para Recordatorios de Documentos por Vencer y Finalización
-- ==============================================================================

-- 1. Tabla de Preferencias de Notificaciones
CREATE TABLE IF NOT EXISTS public.user_notification_settings (
    user_id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    notify_document_status_changes BOOLEAN NOT NULL DEFAULT true,
    notify_expiring_documents BOOLEAN NOT NULL DEFAULT true,
    expiring_documents_lead_days INTEGER NOT NULL DEFAULT 2 CHECK (expiring_documents_lead_days IN (1, 2, 3)),
    notify_finalization_reminders BOOLEAN NOT NULL DEFAULT true,
    finalization_reminder_days INTEGER NOT NULL DEFAULT 3 CHECK (finalization_reminder_days IN (1, 3, 5, 7)),
    notify_report_finalization BOOLEAN NOT NULL DEFAULT true,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.user_notification_settings ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can view their own notification settings" ON public.user_notification_settings;
CREATE POLICY "Users can view their own notification settings"
    ON public.user_notification_settings FOR SELECT
    USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can insert/update their own notification settings" ON public.user_notification_settings;
CREATE POLICY "Users can insert/update their own notification settings"
    ON public.user_notification_settings FOR ALL
    USING (auth.uid() = user_id)
    WITH CHECK (auth.uid() = user_id);

-- 2. Tabla de Tokens Push FCM de Dispositivos
CREATE TABLE IF NOT EXISTS public.user_fcm_tokens (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    token TEXT NOT NULL UNIQUE,
    platform TEXT NOT NULL CHECK (platform IN ('android', 'ios', 'web')),
    device_name TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.user_fcm_tokens ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can manage their own FCM tokens" ON public.user_fcm_tokens;
CREATE POLICY "Users can manage their own FCM tokens"
    ON public.user_fcm_tokens FOR ALL
    USING (auth.uid() = user_id)
    WITH CHECK (auth.uid() = user_id);

CREATE INDEX IF NOT EXISTS idx_user_fcm_tokens_user_id ON public.user_fcm_tokens(user_id);

-- 3. Tabla Principal de Notificaciones
CREATE TABLE IF NOT EXISTS public.notifications (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    type TEXT NOT NULL,
    title TEXT NOT NULL,
    message TEXT NOT NULL,
    data JSONB NOT NULL DEFAULT '{}'::jsonb,
    is_read BOOLEAN NOT NULL DEFAULT false,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    read_at TIMESTAMPTZ
);

ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can view their own notifications" ON public.notifications;
CREATE POLICY "Users can view their own notifications"
    ON public.notifications FOR SELECT
    USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can update their own notifications" ON public.notifications;
CREATE POLICY "Users can update their own notifications"
    ON public.notifications FOR UPDATE
    USING (auth.uid() = user_id)
    WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can delete their own notifications" ON public.notifications;
CREATE POLICY "Users can delete their own notifications"
    ON public.notifications FOR DELETE
    USING (auth.uid() = user_id);

CREATE INDEX IF NOT EXISTS idx_notifications_user_is_read ON public.notifications(user_id, is_read);
CREATE INDEX IF NOT EXISTS idx_notifications_created_at ON public.notifications(user_id, created_at DESC);

-- Habilitar replicación Realtime en la tabla notifications si la publicación supabase_realtime existe
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime') THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE public.notifications;
    END IF;
EXCEPTION
    WHEN duplicate_object THEN NULL;
END $$;


-- 4. Triggers de Base de Datos para Notificaciones Automáticas

-- Trigger 4.1: Notificación ante cambios de estado en Cotizaciones
CREATE OR REPLACE FUNCTION public.handle_quote_status_change_notification()
RETURNS TRIGGER AS $$
DECLARE
    v_user_settings RECORD;
    v_title TEXT;
    v_msg TEXT;
    v_client_name TEXT := 'Un cliente';
BEGIN
    IF OLD.status IS DISTINCT FROM NEW.status THEN
        SELECT * INTO v_user_settings
        FROM public.user_notification_settings
        WHERE user_id = NEW.user_id;

        IF v_user_settings IS NULL OR v_user_settings.notify_document_status_changes = true THEN
            SELECT name INTO v_client_name FROM public.clients WHERE id = NEW.client_id;

            IF NEW.status = 'opened' THEN
                v_title := 'Cotización Vista';
                v_msg := 'El cliente ' || COALESCE(v_client_name, '') || ' ha abierto la cotización ' || COALESCE(NEW.quote_number, '') || ' desde el visor web.';
            ELSIF NEW.status = 'review' THEN
                v_title := 'Cotización en Evaluación';
                v_msg := 'El cliente ' || COALESCE(v_client_name, '') || ' está evaluando la cotización ' || COALESCE(NEW.quote_number, '') || '.';
            ELSIF NEW.status = 'approved' THEN
                v_title := '¡Cotización Aprobada!';
                v_msg := 'El cliente ' || COALESCE(v_client_name, '') || ' ha aprobado la cotización ' || COALESCE(NEW.quote_number, '') || ' por $' || TO_CHAR(NEW.total, 'FM999,999,990.00') || '.';
            ELSIF NEW.status = 'rejected' THEN
                v_title := 'Cotización Rechazada';
                v_msg := 'El cliente ' || COALESCE(v_client_name, '') || ' ha rechazado la cotización ' || COALESCE(NEW.quote_number, '') || '.';
            END IF;

            IF v_title IS NOT NULL THEN
                INSERT INTO public.notifications (user_id, type, title, message, data)
                VALUES (
                    NEW.user_id,
                    'quote_status',
                    v_title,
                    v_msg,
                    jsonb_build_object(
                        'quote_id', NEW.id,
                        'quote_number', NEW.quote_number,
                        'status', NEW.status,
                        'total', NEW.total,
                        'client_name', v_client_name,
                        'route', '/quotes/view/' || NEW.id
                    )
                );
            END IF;
        END IF;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS tr_quote_status_notification ON public.quotes;
CREATE TRIGGER tr_quote_status_notification
    AFTER UPDATE OF status ON public.quotes
    FOR EACH ROW
    EXECUTE FUNCTION public.handle_quote_status_change_notification();


-- Trigger 4.2: Notificación ante cambios de estado en Órdenes de Compra
CREATE OR REPLACE FUNCTION public.handle_supplier_order_status_notification()
RETURNS TRIGGER AS $$
DECLARE
    v_user_settings RECORD;
    v_title TEXT;
    v_msg TEXT;
    v_supplier_name TEXT := 'El proveedor';
BEGIN
    IF OLD.status IS DISTINCT FROM NEW.status THEN
        SELECT * INTO v_user_settings
        FROM public.user_notification_settings
        WHERE user_id = NEW.user_id;

        IF v_user_settings IS NULL OR v_user_settings.notify_document_status_changes = true THEN
            SELECT commercial_name INTO v_supplier_name FROM public.suppliers WHERE id = NEW.supplier_id;

            IF NEW.status = 'approved' THEN
                v_title := 'Orden de Compra Aprobada';
                v_msg := COALESCE(v_supplier_name, 'El proveedor') || ' ha aprobado la orden ' || COALESCE(NEW.order_number, '') || '.';
            ELSIF NEW.status = 'rejected' THEN
                v_title := 'Orden de Compra Rechazada';
                v_msg := COALESCE(v_supplier_name, 'El proveedor') || ' ha rechazado la orden ' || COALESCE(NEW.order_number, '') || '.';
            END IF;

            IF v_title IS NOT NULL THEN
                INSERT INTO public.notifications (user_id, type, title, message, data)
                VALUES (
                    NEW.user_id,
                    'supplier_order_status',
                    v_title,
                    v_msg,
                    jsonb_build_object(
                        'order_id', NEW.id,
                        'order_number', NEW.order_number,
                        'status', NEW.status,
                        'supplier_name', v_supplier_name,
                        'route', '/supplier-orders/view/' || NEW.id
                    )
                );
            END IF;
        END IF;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS tr_supplier_order_status_notification ON public.supplier_orders;
CREATE TRIGGER tr_supplier_order_status_notification
    AFTER UPDATE OF status ON public.supplier_orders
    FOR EACH ROW
    EXECUTE FUNCTION public.handle_supplier_order_status_notification();


-- Trigger 4.3: Verificación de Perfil / KYC (Obligatoria e incondicional)
CREATE OR REPLACE FUNCTION public.handle_profile_verification_notification()
RETURNS TRIGGER AS $$
BEGIN
    IF OLD.verification_status IS DISTINCT FROM NEW.verification_status THEN
        IF NEW.verification_status = 'verified' THEN
            INSERT INTO public.notifications (user_id, type, title, message, data)
            VALUES (
                NEW.id,
                'profile_verified',
                '¡Perfil Verificado!',
                'Tu documentación fiscal y comercial ha sido aprobada con éxito. Ya cuentas con la insignia oficial en tus documentos.',
                jsonb_build_object('route', '/profile/verification')
            );
        ELSIF NEW.verification_status = 'rejected' THEN
            INSERT INTO public.notifications (user_id, type, title, message, data)
            VALUES (
                NEW.id,
                'profile_rejected',
                'Verificación de Perfil Rechazada',
                'Tu solicitud de verificación requiere ajustes en los documentos presentados. Ingresa para actualizarla.',
                jsonb_build_object('route', '/profile/verification')
            );
        END IF;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS tr_profile_verification_notification ON public.profiles;
CREATE TRIGGER tr_profile_verification_notification
    AFTER UPDATE OF verification_status ON public.profiles
    FOR EACH ROW
    EXECUTE FUNCTION public.handle_profile_verification_notification();


-- 5. Función RPC de Generación de Recordatorios Temporales
CREATE OR REPLACE FUNCTION public.check_and_generate_document_reminders(p_user_id UUID)
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_settings RECORD;
    v_quote RECORD;
    v_order RECORD;
    v_report RECORD;
    v_count INTEGER := 0;
    v_exp_date DATE;
    v_days_left INTEGER;
BEGIN
    -- 1. Cargar o crear preferencias del usuario
    SELECT * INTO v_settings 
    FROM public.user_notification_settings 
    WHERE user_id = p_user_id;

    IF v_settings IS NULL THEN
        INSERT INTO public.user_notification_settings (user_id)
        VALUES (p_user_id)
        RETURNING * INTO v_settings;
    END IF;

    -- 2. Cotizaciones por Vencer
    IF v_settings.notify_expiring_documents = true THEN
        FOR v_quote IN
            SELECT q.id, q.quote_number, q.date_issued, q.validity_days, q.total,
                   c.name AS client_name, co.phone AS contact_phone
            FROM public.quotes q
            LEFT JOIN public.clients c ON c.id = q.client_id
            LEFT JOIN public.contacts co ON co.id = q.contact_id
            WHERE q.user_id = p_user_id
              AND q.status IN ('sent', 'resent', 'opened', 'review')
        LOOP
            v_exp_date := v_quote.date_issued + (v_quote.validity_days || ' days')::INTERVAL;
            v_days_left := (v_exp_date - CURRENT_DATE);

            IF v_days_left >= 0 AND v_days_left <= v_settings.expiring_documents_lead_days THEN
                IF NOT EXISTS (
                    SELECT 1 FROM public.notifications
                    WHERE user_id = p_user_id
                      AND type = 'expiring_quote'
                      AND (data->>'quote_id')::UUID = v_quote.id
                      AND created_at >= NOW() - INTERVAL '3 days'
                ) THEN
                    INSERT INTO public.notifications (user_id, type, title, message, data)
                    VALUES (
                        p_user_id,
                        'expiring_quote',
                        'Cotización por vencer',
                        'La cotización ' || v_quote.quote_number || ' enviada a ' || COALESCE(v_quote.client_name, 'cliente') || ' vence el ' || TO_CHAR(v_exp_date, 'DD/MM/YYYY') || ' (en ' || v_days_left || ' días) y no ha recibido respuesta.',
                        jsonb_build_object(
                            'quote_id', v_quote.id,
                            'quote_number', v_quote.quote_number,
                            'client_name', v_quote.client_name,
                            'phone', v_quote.contact_phone,
                            'total', v_quote.total,
                            'expires_at', v_exp_date,
                            'route', '/quotes/view/' || v_quote.id
                        )
                    );
                    v_count := v_count + 1;
                END IF;
            END IF;
        END LOOP;
    END IF;

    -- 3. Cotizaciones aprobadas pendientes de finalizar
    IF v_settings.notify_finalization_reminders = true THEN
        FOR v_quote IN
            SELECT q.id, q.quote_number, q.updated_at
            FROM public.quotes q
            WHERE q.user_id = p_user_id
              AND q.status = 'approved'
              AND q.updated_at <= NOW() - (v_settings.finalization_reminder_days || ' days')::INTERVAL
        LOOP
            IF NOT EXISTS (
                SELECT 1 FROM public.notifications
                WHERE user_id = p_user_id
                  AND type = 'quote_finalization_reminder'
                  AND (data->>'quote_id')::UUID = v_quote.id
                  AND created_at >= NOW() - INTERVAL '7 days'
            ) THEN
                INSERT INTO public.notifications (user_id, type, title, message, data)
                VALUES (
                    p_user_id,
                    'quote_finalization_reminder',
                    'Recordatorio: Finalizar Cotización',
                    'La cotización ' || v_quote.quote_number || ' fue aprobada hace ' || v_settings.finalization_reminder_days || ' días. Recuerda marcarla como Finalizada si el trabajo fue concluido.',
                    jsonb_build_object(
                        'quote_id', v_quote.id,
                        'quote_number', v_quote.quote_number,
                        'route', '/quotes/view/' || v_quote.id
                    )
                );
                v_count := v_count + 1;
            END IF;
        END LOOP;

        -- 4. Órdenes de compra aprobadas pendientes de finalizar
        FOR v_order IN
            SELECT so.id, so.order_number, so.updated_at
            FROM public.supplier_orders so
            WHERE so.user_id = p_user_id
              AND so.status = 'approved'
              AND so.updated_at <= NOW() - (v_settings.finalization_reminder_days || ' days')::INTERVAL
        LOOP
            IF NOT EXISTS (
                SELECT 1 FROM public.notifications
                WHERE user_id = p_user_id
                  AND type = 'supplier_order_finalization_reminder'
                  AND (data->>'order_id')::UUID = v_order.id
                  AND created_at >= NOW() - INTERVAL '7 days'
            ) THEN
                INSERT INTO public.notifications (user_id, type, title, message, data)
                VALUES (
                    p_user_id,
                    'supplier_order_finalization_reminder',
                    'Recordatorio: Finalizar Orden de Compra',
                    'La orden ' || v_order.order_number || ' fue aprobada hace ' || v_settings.finalization_reminder_days || ' días. Recuerda marcarla como Finalizada tras recibir los insumos.',
                    jsonb_build_object(
                        'order_id', v_order.id,
                        'order_number', v_order.order_number,
                        'route', '/supplier-orders/view/' || v_order.id
                    )
                );
                v_count := v_count + 1;
            END IF;
        END LOOP;
    END IF;

    -- 5. Reportes de servicio pendientes de finalizar (24h post ejecución)
    IF v_settings.notify_report_finalization = true THEN
        FOR v_report IN
            SELECT sr.id, sr.report_number, sr.service_date, sr.service_end_date
            FROM public.service_reports sr
            WHERE sr.user_id = p_user_id
              AND sr.status != 'finalized'
              AND CURRENT_DATE > COALESCE(sr.service_end_date, sr.service_date) + INTERVAL '1 day'
        LOOP
            IF NOT EXISTS (
                SELECT 1 FROM public.notifications
                WHERE user_id = p_user_id
                  AND type = 'report_finalization_reminder'
                  AND (data->>'report_id')::UUID = v_report.id
                  AND created_at >= NOW() - INTERVAL '5 days'
            ) THEN
                INSERT INTO public.notifications (user_id, type, title, message, data)
                VALUES (
                    p_user_id,
                    'report_finalization_reminder',
                    'Recordatorio: Finalizar Reporte',
                    'El servicio del reporte ' || v_report.report_number || ' concluyó. Recuerda completarlo y finalizarlo para cerrar el ciclo.',
                    jsonb_build_object(
                        'report_id', v_report.id,
                        'report_number', v_report.report_number,
                        'route', '/reports/view/' || v_report.id
                    )
                );
                v_count := v_count + 1;
            END IF;
        END LOOP;
    END IF;

    RETURN v_count;
END;
$$;

GRANT EXECUTE ON FUNCTION public.check_and_generate_document_reminders(UUID) TO authenticated, service_role;
