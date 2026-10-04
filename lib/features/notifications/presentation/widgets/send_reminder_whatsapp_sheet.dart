import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/providers/credits_providers.dart';
import '../../../../core/services/whatsapp_repository.dart';
import '../../../../shared/widgets/app_toast.dart';
import '../../../../shared/widgets/credit_banner_card.dart';
import '../../../../shared/widgets/custom_text_field.dart';
import '../../domain/entities/app_notification.dart';
import '../providers/notifications_providers.dart';

class SendReminderWhatsAppSheet extends ConsumerStatefulWidget {
  final AppNotification notification;

  const SendReminderWhatsAppSheet({super.key, required this.notification});

  @override
  ConsumerState<SendReminderWhatsAppSheet> createState() =>
      _SendReminderWhatsAppSheetState();
}

class _SendReminderWhatsAppSheetState
    extends ConsumerState<SendReminderWhatsAppSheet> {
  late final TextEditingController _phoneController;
  late final TextEditingController _messageController;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    final data = widget.notification.data;
    final phone = data['phone']?.toString() ?? '';
    final quoteNumber = data['quote_number']?.toString() ?? '';
    final clientName = data['client_name']?.toString() ?? 'estimado cliente';

    _phoneController = TextEditingController(text: phone);
    _messageController = TextEditingController(
      text:
          'Hola $clientName, te recordamos que la cotización $quoteNumber está próxima a vencer. Por favor confírmanos si requieres alguna aclaración o ajuste.',
    );
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _handleSend() async {
    final phone = _phoneController.text.trim();
    if (phone.isEmpty) {
      AppToast.warning(context, message: 'Ingresa el número de teléfono del cliente');
      return;
    }

    setState(() => _isLoading = true);

    try {
      final creditsStatus = await ref.read(userCreditsStatusProvider.future);
      if (creditsStatus.remainingCredits < 1) {
        if (!mounted) return;
        AppToast.error(
          context,
          message: 'No dispones de créditos para enviar este WhatsApp',
        );
        setState(() => _isLoading = false);
        return;
      }

      final quoteNumber = widget.notification.data['quote_number']?.toString() ?? '';
      final quoteId = widget.notification.data['quote_id']?.toString() ?? '';

      // 1. Enviar mensaje vía WhatsApp Repository (Edge function / Meta API)
      await ref.read(whatsappRepositoryProvider).sendMessage(
        phone: phone.replaceAll('+', '').replaceAll(' ', ''),
        templateName: 'quote_reminder',
        bodyVariables: [
          widget.notification.data['client_name']?.toString() ?? 'Cliente',
          quoteNumber,
          _messageController.text.trim(),
        ],
      );

      // 2. Descontar 1 crédito
      await ref.read(creditsRepositoryProvider).consumeCredit(
        documentType: 'quote',
        channel: 'whatsapp',
        referenceId: quoteId,
        documentNumber: quoteNumber,
      );

      // 3. Marcar notificación como leída
      await ref
          .read(notificationsRepositoryProvider)
          .markAsRead(widget.notification.id);
      ref.read(unreadNotificationsCountProvider.notifier).decrement();

      if (!mounted) return;
      AppToast.success(
        context,
        message: 'Recordatorio enviado y 1 crédito descontado con éxito',
      );
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      AppToast.error(context, message: 'Error al enviar recordatorio: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final creditAsync = ref.watch(userCreditsStatusProvider);

    return Container(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: colors.outlineVariant,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Recordar por WhatsApp',
            style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            'Envía un recordatorio formal directamente al cliente con el enlace a su cotización.',
            style: textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),

          // Tarjeta de Créditos
          creditAsync.when(
            data: (status) => CreditBannerCard(
              remainingCredits: status.remainingCredits,
              cost: 1,
            ),
            loading: () => const LinearProgressIndicator(),
            error: (_, _) => const SizedBox.shrink(),
          ),
          const SizedBox(height: 16),

          CustomTextField(
            label: 'Teléfono del Cliente',
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            prefixIcon: const Icon(Icons.phone),
          ),
          const SizedBox(height: 12),

          CustomTextField(
            label: 'Mensaje de Recordatorio',
            controller: _messageController,
            maxLines: 3,
          ),
          const SizedBox(height: 20),

          FilledButton.icon(
            icon: _isLoading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.send),
            label: Text(
              _isLoading
                  ? 'Enviando...'
                  : 'Enviar Recordatorio (1 Crédito)',
            ),
            onPressed: _isLoading ? null : _handleSend,
          ),
        ],
      ),
    );
  }
}
