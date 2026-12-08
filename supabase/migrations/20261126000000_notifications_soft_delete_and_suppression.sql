-- ==============================================================================
-- Migración: Soft Delete y Supresión Inteligente de Recordatorios en Notificaciones
-- Archivo: 20261126000000_notifications_soft_delete_and_suppression.sql
-- ==============================================================================

-- 1. Añadir columnas de control a la tabla public.notifications
ALTER TABLE public.notifications
    ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMPTZ DEFAULT NULL,
    ADD COLUMN IF NOT EXISTS suppress_future_reminders BOOLEAN NOT NULL DEFAULT false,
    ADD COLUMN IF NOT EXISTS occurrence_number INTEGER NOT NULL DEFAULT 1;

-- 2. Índices de optimización
-- Índice parcial para consultas de notificaciones activas del usuario
CREATE INDEX IF NOT EXISTS idx_notifications_user_active
    ON public.notifications(user_id, created_at DESC)
    WHERE deleted_at IS NULL;

-- Índice para búsquedas rápidas por usuario y tipo (utilizado para calcular ocurrencias y supresiones)
CREATE INDEX IF NOT EXISTS idx_notifications_user_type_created
    ON public.notifications(user_id, type, created_at DESC);

-- 3. Reemplazar atómicamente la función RPC check_and_generate_document_reminders
DROP FUNCTION IF EXISTS public.check_and_generate_document_reminders(UUID);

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
    v_occurrence INTEGER;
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

    -- 2. Cotizaciones por Vencer (Ventana de enfriamiento: 3 días)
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
                      AND (data->>'quote_id') = v_quote.id::TEXT
                      AND (
                          suppress_future_reminders = true
                          OR created_at >= NOW() - INTERVAL '3 days'
                      )
                ) THEN
                    SELECT COUNT(*) + 1 INTO v_occurrence
                    FROM public.notifications
                    WHERE user_id = p_user_id
                      AND type = 'expiring_quote'
                      AND (data->>'quote_id') = v_quote.id::TEXT;

                    INSERT INTO public.notifications (user_id, type, title, message, data, occurrence_number)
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
                        ),
                        v_occurrence
                    );
                    v_count := v_count + 1;
                END IF;
            END IF;
        END LOOP;
    END IF;

    -- 3. Cotizaciones aprobadas pendientes de finalizar (Ventana de enfriamiento: 7 días)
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
                  AND (data->>'quote_id') = v_quote.id::TEXT
                  AND (
                      suppress_future_reminders = true
                      OR created_at >= NOW() - INTERVAL '7 days'
                  )
            ) THEN
                SELECT COUNT(*) + 1 INTO v_occurrence
                FROM public.notifications
                WHERE user_id = p_user_id
                  AND type = 'quote_finalization_reminder'
                  AND (data->>'quote_id') = v_quote.id::TEXT;

                INSERT INTO public.notifications (user_id, type, title, message, data, occurrence_number)
                VALUES (
                    p_user_id,
                    'quote_finalization_reminder',
                    'Recordatorio: Finalizar Cotización',
                    'La cotización ' || v_quote.quote_number || ' fue aprobada hace ' || v_settings.finalization_reminder_days || ' días. Recuerda marcarla como Finalizada si el trabajo fue concluido.',
                    jsonb_build_object(
                        'quote_id', v_quote.id,
                        'quote_number', v_quote.quote_number,
                        'route', '/quotes/view/' || v_quote.id
                    ),
                    v_occurrence
                );
                v_count := v_count + 1;
            END IF;
        END LOOP;

        -- 4. Órdenes de compra aprobadas pendientes de finalizar (Ventana de enfriamiento: 7 días)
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
                  AND (data->>'order_id') = v_order.id::TEXT
                  AND (
                      suppress_future_reminders = true
                      OR created_at >= NOW() - INTERVAL '7 days'
                  )
            ) THEN
                SELECT COUNT(*) + 1 INTO v_occurrence
                FROM public.notifications
                WHERE user_id = p_user_id
                  AND type = 'supplier_order_finalization_reminder'
                  AND (data->>'order_id') = v_order.id::TEXT;

                INSERT INTO public.notifications (user_id, type, title, message, data, occurrence_number)
                VALUES (
                    p_user_id,
                    'supplier_order_finalization_reminder',
                    'Recordatorio: Finalizar Orden de Compra',
                    'La orden ' || v_order.order_number || ' fue aprobada hace ' || v_settings.finalization_reminder_days || ' días. Recuerda marcarla como Finalizada tras recibir los insumos.',
                    jsonb_build_object(
                        'order_id', v_order.id,
                        'order_number', v_order.order_number,
                        'route', '/supplier-orders/view/' || v_order.id
                    ),
                    v_occurrence
                );
                v_count := v_count + 1;
            END IF;
        END LOOP;
    END IF;

    -- 5. Reportes de servicio pendientes de finalizar (Ventana de enfriamiento: 5 días)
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
                  AND (data->>'report_id') = v_report.id::TEXT
                  AND (
                      suppress_future_reminders = true
                      OR created_at >= NOW() - INTERVAL '5 days'
                  )
            ) THEN
                SELECT COUNT(*) + 1 INTO v_occurrence
                FROM public.notifications
                WHERE user_id = p_user_id
                  AND type = 'report_finalization_reminder'
                  AND (data->>'report_id') = v_report.id::TEXT;

                INSERT INTO public.notifications (user_id, type, title, message, data, occurrence_number)
                VALUES (
                    p_user_id,
                    'report_finalization_reminder',
                    'Recordatorio: Finalizar Reporte',
                    'El servicio del reporte ' || v_report.report_number || ' concluyó. Recuerda completarlo y finalizarlo para cerrar el ciclo.',
                    jsonb_build_object(
                        'report_id', v_report.id,
                        'report_number', v_report.report_number,
                        'route', '/reports/view/' || v_report.id
                    ),
                    v_occurrence
                );
                v_count := v_count + 1;
            END IF;
        END LOOP;
    END IF;

    RETURN v_count;
END;
$$;

GRANT EXECUTE ON FUNCTION public.check_and_generate_document_reminders(UUID) TO authenticated, service_role;
