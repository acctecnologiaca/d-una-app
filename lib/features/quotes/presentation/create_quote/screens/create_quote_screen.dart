import 'package:d_una_app/shared/widgets/app_toast.dart';
import 'package:d_una_app/shared/widgets/draft_toast.dart';
import 'package:d_una_app/features/quotes/presentation/create_quote/providers/create_quote_provider.dart';
import 'package:d_una_app/features/quotes/presentation/view_quote/providers/view_quote_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../../shared/widgets/standard_app_bar.dart';
import '../../../../../shared/widgets/custom_extended_fab.dart';
import '../tabs/quote_products_tab.dart';
import '../tabs/quote_services_tab.dart';
import '../tabs/quote_details_tab.dart';
import '../tabs/quote_conditions_tab.dart';
import '../tabs/quote_summary_tab.dart';
import '../../../../../shared/widgets/custom_action_sheet.dart';
import '../../../../../shared/widgets/bottom_sheet_action_item.dart';
import '../../../../../shared/widgets/custom_dialog.dart';
import '../../../../supplier_orders/domain/models/supplier_order_status.dart';
import '../../../../supplier_orders/presentation/supplier_orders_list/providers/supplier_orders_providers.dart';
import '../../../domain/models/quote_model.dart' show QuoteStatus;
import '../../quotes_list/providers/quotes_provider.dart';
import 'package:d_una_app/core/providers/network_status_provider.dart';
import '../providers/quote_validation_provider.dart';

class CreateQuoteScreen extends ConsumerStatefulWidget {
  final String? quoteId;
  const CreateQuoteScreen({super.key, this.quoteId});

  @override
  ConsumerState<CreateQuoteScreen> createState() => _CreateQuoteScreenState();
}

class _CreateQuoteScreenState extends ConsumerState<CreateQuoteScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late final AppLifecycleListener _lifecycleListener;
  bool _hasInitializedTab = false;
  bool _isSavedSuccess = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);

    _tabController.addListener(() {
      if (!_tabController.indexIsChanging && !_isSavedSuccess) {
        setState(() {});
        ref
            .read(createQuoteProvider.notifier)
            .autoSaveDraft(
              tabIndex: _tabController.index,
              quoteId: widget.quoteId,
            );
      }
    });

    _lifecycleListener = AppLifecycleListener(
      onPause: () {
        if (!_isSavedSuccess) {
          ref
              .read(createQuoteProvider.notifier)
              .autoSaveDraft(
                tabIndex: _tabController.index,
                quoteId: widget.quoteId,
              );
        }
      },
      onInactive: () {
        if (!_isSavedSuccess) {
          ref
              .read(createQuoteProvider.notifier)
              .autoSaveDraft(
                tabIndex: _tabController.index,
                quoteId: widget.quoteId,
              );
        }
      },
    );

    // Initialize state only if needed
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final currentState = ref.read(createQuoteProvider);

      if (widget.quoteId != null) {
        // Modo EDICIÓN:
        if (currentState.quote?.id == widget.quoteId) {
          // La cotización ya está cargada en memoria (p. ej. producto/servicio agregado desde Action Sheet).
          // Verificamos si hay borrador para sincronizar el tabIndex sin destruir el estado en memoria.
          final draft = await ref
              .read(createQuoteProvider.notifier)
              .checkAndRestoreDraft(quoteId: widget.quoteId);
          if (draft != null && mounted) {
            setState(() {
              if (draft.tabIndex >= 0 && draft.tabIndex < 5) {
                _tabController.index = draft.tabIndex;
              }
            });
          }
        } else {
          // La cotización no está en memoria (ej. apertura directa desde listado o detalle).
          // 1. Buscar si existen cambios locales no guardados para esta cotización
          final draft = await ref
              .read(createQuoteProvider.notifier)
              .checkAndRestoreDraft(quoteId: widget.quoteId);

          if (draft != null && mounted) {
            setState(() {
              if (draft.tabIndex >= 0 && draft.tabIndex < 5) {
                _tabController.index = draft.tabIndex;
              }
            });

            DraftToast.show(
              context,
              message: 'Cambios restaurados automáticamente',
              onDiscard: () async {
                final colors = Theme.of(context).colorScheme;
                final shouldDiscard = await CustomDialog.show<bool>(
                  context: context,
                  dialog: CustomDialog.destructive(
                    title: '¿Descartar cambios locales?',
                    contentText:
                        'Se eliminarán las modificaciones sin guardar y se recargarán los datos del servidor.',
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Cancelar'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(context, true),
                        style: FilledButton.styleFrom(
                          backgroundColor: colors.error,
                          foregroundColor: colors.onError,
                        ),
                        child: const Text('Descartar'),
                      ),
                    ],
                  ),
                );

                if (shouldDiscard == true && mounted) {
                  await ref
                      .read(createQuoteProvider.notifier)
                      .clearDraft(quoteId: widget.quoteId);
                  await ref
                      .read(createQuoteProvider.notifier)
                      .loadQuote(widget.quoteId!);
                  setState(() {
                    _tabController.index = 0;
                  });
                }
              },
            );
          } else {
            // No hay borrador local, cargar datos frescos desde la base de datos
            ref.read(createQuoteProvider.notifier).loadQuote(widget.quoteId!);
          }
        }
      } else {
        // Modo CREACIÓN (nueva cotización):
        if (currentState.quote != null && currentState.quote!.id.isNotEmpty) {
          ref
              .read(createQuoteProvider.notifier)
              .reset(clearPersistedDraft: false);
        }

        final draft = await ref
            .read(createQuoteProvider.notifier)
            .checkAndRestoreDraft();
        if (draft != null && mounted) {
          setState(() {
            if (draft.tabIndex >= 0 && draft.tabIndex < 6) {
              _tabController.index = draft.tabIndex;
            }
          });

          DraftToast.show(
            context,
            message: 'Cambios restaurados automáticamente',
            onDiscard: () async {
              final shouldDiscard = await _showDiscardDialog();
              if (shouldDiscard && mounted) {
                await ref.read(createQuoteProvider.notifier).clearDraft();
                ref
                    .read(createQuoteProvider.notifier)
                    .reset(clearPersistedDraft: true);
                ref.read(createQuoteProvider.notifier).initQuote();
                setState(() {
                  _tabController.index = 0;
                });
              }
            },
          );
        } else {
          final currentNum = ref.read(createQuoteProvider).currentQuoteNumber;
          if (currentNum == null || currentNum.isEmpty) {
            ref.read(createQuoteProvider.notifier).initQuote();
          }
        }
      }

      if (widget.quoteId != null &&
          currentState.quote?.status == QuoteStatus.finalized.dbValue) {
        if (mounted) {
          AppToast.warning(
            context,
            message: 'La cotización está finalizada y no se puede editar.',
          );
          context.pop();
        }
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_hasInitializedTab && _tabController.index == 0) {
      final tabStr = GoRouterState.of(context).uri.queryParameters['tab'];
      if (tabStr != null) {
        final initialTab = int.tryParse(tabStr);
        if (initialTab != null && initialTab >= 0 && initialTab < 5) {
          _tabController.index = initialTab;
        }
      }
      _hasInitializedTab = true;
    }
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _handlePop() async {
    if (_isSavedSuccess) {
      ref
          .read(createQuoteProvider.notifier)
          .reset(clearPersistedDraft: true, quoteId: widget.quoteId);
      context.pop();
      return;
    }

    final state = ref.read(createQuoteProvider);
    final hasDataOrChanges = state.hasChanges;

    await ref
        .read(createQuoteProvider.notifier)
        .saveDraftNow(tabIndex: _tabController.index, quoteId: widget.quoteId);
    ref
        .read(createQuoteProvider.notifier)
        .reset(clearPersistedDraft: false, quoteId: widget.quoteId);
    if (!mounted) return;

    if (hasDataOrChanges) {
      AppToast.info(
        context,
        message: 'Cambios guardados temporalmente',
        icon: Icons.bookmark_added_outlined,
      );
    }

    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<NetworkStatusState>(networkStatusProvider, (previous, next) {
      if (previous != null && !previous.isOnline && next.isOnline) {
        ref.read(quoteValidationProvider(null).notifier).startValidation();
      }
    });

    final colors = Theme.of(context).colorScheme;
    final state = ref.watch(createQuoteProvider);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _handlePop();
      },
      child: Scaffold(
        appBar: StandardAppBar(
          title: widget.quoteId != null
              ? 'Editar cotización'
              : 'Nueva cotización',
          subtitle: state.clientName != null
              ? '${state.currentQuoteNumber} (${state.clientName})'
              : (state.currentQuoteNumber != null
                    ? '${state.currentQuoteNumber}'
                    : 'Cargando...'),
          actions: [
            if (widget.quoteId != null)
              IconButton(
                icon: Icon(
                  Icons.save_outlined,
                  color: state.hasChanges
                      ? colors.onSurfaceVariant
                      : colors.onSurfaceVariant.withValues(alpha: 0.38),
                ),
                tooltip: state.hasChanges
                    ? 'Guardar cambios'
                    : 'Sin modificaciones',
                onPressed: state.hasChanges
                    ? () => _handleSaveInEditMode(ref)
                    : null,
              ),
            IconButton(
              icon: Icon(Icons.more_vert, color: colors.onSurfaceVariant),
              onPressed: () => _showActionsMenu(ref),
            ),
          ],
          bottom: TabBar(
            controller: _tabController,
            isScrollable: true,
            labelColor: colors.primary,
            unselectedLabelColor: colors.onSurfaceVariant,
            indicatorColor: colors.primary,
            labelStyle: const TextStyle(fontWeight: FontWeight.bold),
            tabs: const [
              Tab(text: 'General'),
              Tab(text: 'Productos'),
              Tab(text: 'Servicios'),
              Tab(text: 'Condiciones'),
              Tab(text: 'Resúmen'),
            ],
          ),
        ),
        body: SafeArea(
          child: TabBarView(
            controller: _tabController,
            children: [
              const QuoteDetailsTab(),
              const QuoteProductsTab(),
              const QuoteServicesTab(),
              const QuoteConditionsTab(),
              QuoteSummaryTab(
                onNavigateToTab: (index) {
                  _tabController.animateTo(index);
                },
              ),
            ],
          ),
        ),
        floatingActionButton: _buildFab(),
      ),
    );
  }

  Widget? _buildFab() {
    final state = ref.watch(createQuoteProvider);

    // Only show FAB on Products (1), Services (2), Conditions (3), and Summary (4) tabs
    if (_tabController.index != 1 &&
        _tabController.index != 2 &&
        _tabController.index != 3 &&
        _tabController.index != 4) {
      return null;
    }

    if (_tabController.index == 4) {
      return CustomExtendedFab(
        label: state.isLoading ? 'Guardando...' : 'Guardar',
        icon: state.isLoading ? Icons.hourglass_empty : Icons.save_outlined,
        isEnabled:
            state.isReadyToFinalize && state.hasChanges && !state.isLoading,
        onPressed: () async {
          if (widget.quoteId != null) {
            await _handleSaveInEditMode(ref);
            return;
          }

          final success = await ref
              .read(createQuoteProvider.notifier)
              .createQuote();

          if (!mounted) return;

          if (success) {
            _isSavedSuccess = true;
            final quote = ref.read(createQuoteProvider).quote;
            if (quote != null) {
              ref.invalidate(viewQuoteProvider(quote.id));
              ref.invalidate(linkedSupplierOrdersProvider(quote.id));
            }
            final savedQuoteNumber =
                ref.read(createQuoteProvider).quote?.quoteNumber ?? '';
            _showPostSaveOptions(ref, savedQuoteNumber);
          } else {
            AppToast.error(
              context,
              message:
                  ref.read(createQuoteProvider).error ?? 'Error al guardar',
            );
          }
        },
      );
    }

    return CustomExtendedFab(
      onPressed: () {
          if (_tabController.index == 1) {
            context.push('/quotes/create/select-product');
          } else if (_tabController.index == 2) {
            context.push('/quotes/create/select-service');
          } else if (_tabController.index == 3) {
            final currentUri = GoRouterState.of(
              context,
            ).uri.replace(queryParameters: {'tab': '3'});
            final encodedUri = Uri.encodeComponent(currentUri.toString());
            context.push('/quotes/create/conditions?returnTo=$encodedUri');
          }
        },
        icon: Icons.add,
        label: 'Agregar',
      );
  }

  void _showActionsMenu(WidgetRef ref) {
    final state = ref.read(createQuoteProvider);
    final notifier = ref.read(createQuoteProvider.notifier);

    CustomActionSheet.show(
      context: context,
      title: 'Opciones de cotización',
      actions: [
        BottomSheetActionItem(
          icon: Icons.bookmark_add_outlined,
          label: 'Guardar y continuar luego',
          subtitle: 'Guarda un borrador local para continuar luego',
          enabled: state.hasChanges,
          onTap: () async {
            context.pop(); // Close sheet

            // En modo edición, usar el flujo con validación de OCs
            if (widget.quoteId != null) {
              await _handleSaveInEditMode(ref);
              return;
            }

            // Modo creación: guardar directamente
            final success = await notifier.saveAsDraft();
            if (!mounted) return;
            if (success) {
              final quote = ref.read(createQuoteProvider).quote;
              if (quote != null) {
                ref.invalidate(viewQuoteProvider(quote.id));
              }
              ref.invalidate(paginatedQuotesListProvider);
              ref.invalidate(paginatedQuoteSearchProvider);
              context.pop(); // Go back to list
              AppToast.success(
                context,
                message: 'Cotización guardada exitosamente',
              );
            }
          },
        ),
        BottomSheetActionItem(
          icon: Icons.delete_outline,
          label: widget.quoteId != null
              ? 'Descartar cambios locales'
              : 'Descartar borrador',
          subtitle: 'Elimina las modificaciones no guardadas',
          enabled: state.hasChanges,
          onTap: () async {
            context.pop(); // Close sheet
            final shouldDiscard = await _showDiscardDialog();
            if (!shouldDiscard) return;
            await ref
                .read(createQuoteProvider.notifier)
                .clearDraft(quoteId: widget.quoteId);
            ref
                .read(createQuoteProvider.notifier)
                .reset(clearPersistedDraft: true, quoteId: widget.quoteId);
            if (!mounted) return;
            context.pop();
          },
        ),
      ],
    );
  }

  Future<bool> _showDiscardDialog() async {
    final colors = Theme.of(context).colorScheme;
    final isEditing = widget.quoteId != null;
    return await CustomDialog.show<bool>(
          context: context,
          dialog: CustomDialog.destructive(
            title: isEditing
                ? '¿Descartar cambios locales?'
                : '¿Descartar borrador?',
            contentText: isEditing
                ? 'Se eliminarán las modificaciones sin guardar y se recargarán los datos del servidor.'
                : 'Se eliminará el borrador guardado automáticamente y se limpiará el formulario.',
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                style: FilledButton.styleFrom(
                  backgroundColor: colors.error,
                  foregroundColor: colors.onError,
                ),
                child: const Text('Descartar'),
              ),
            ],
          ),
        ) ??
        false;
  }

  void _showPostSaveOptions(WidgetRef ref, String quoteNumber) async {
    _isSavedSuccess = true;
    final savedQuote = ref.read(createQuoteProvider).quote;
    final quoteId = savedQuote?.id;

    final selected = await CustomActionSheet.show<bool>(
      context: context,
      title: 'Cotización $quoteNumber guardada',
      actions: [
        BottomSheetActionItem(
          icon: Icons.send_outlined,
          label: 'Enviar ahora',
          onTap: () {
            ref
                .read(createQuoteProvider.notifier)
                .reset(clearPersistedDraft: true);
            ref.invalidate(paginatedQuotesListProvider);
            ref.invalidate(paginatedQuoteSearchProvider);
            context.pop(true); // Close sheet
            if (quoteId != null) {
              context.pushReplacement(
                '/quotes/view/$quoteId',
                extra: {'triggerSend': true},
              );
            }
          },
        ),
        BottomSheetActionItem(
          icon: Icons.history_outlined,
          label: 'Enviar más tarde',
          onTap: () {
            context.pop(true); // Close sheet
            ref
                .read(createQuoteProvider.notifier)
                .reset(clearPersistedDraft: true);
            ref.invalidate(paginatedQuotesListProvider);
            ref.invalidate(paginatedQuoteSearchProvider);
            context.pop(); // Back to list
          },
        ),
      ],
    );

    if (selected != true && mounted) {
      ref.read(createQuoteProvider.notifier).reset(clearPersistedDraft: true);
      ref.invalidate(paginatedQuotesListProvider);
      ref.invalidate(paginatedQuoteSearchProvider);
      if (Navigator.of(context).canPop()) {
        context.pop();
      }
    }
  }

  Future<void> _handleSaveInEditMode(WidgetRef ref) async {
    final state = ref.read(createQuoteProvider);
    final currentStatus = state.quote?.status;

    // 1. Verificación granular de OCs vinculadas
    if (widget.quoteId != null) {
      try {
        final affectedSbsIds = ref
            .read(createQuoteProvider.notifier)
            .getAffectedSupplierBranchStockIds();

        // Solo evaluar OCs si hay productos afiliados afectados
        if (affectedSbsIds.isNotEmpty) {
          final repo = ref.read(supplierOrdersRepositoryProvider);
          final linked =
              await repo.getSupplierOrdersByQuoteId(widget.quoteId!);

          // Filtrar OCs no canceladas con al menos un item afectado
          final affectedOrders = linked.where((order) {
            if (order.status == SupplierOrderStatus.cancelled) return false;
            if (order.items == null || order.items!.isEmpty) return false;
            return order.items!.any(
              (item) =>
                  item.supplierBranchStockId != null &&
                  affectedSbsIds.contains(item.supplierBranchStockId),
            );
          }).toList();

          if (affectedOrders.isNotEmpty) {
            final draftAffected = affectedOrders
                .where((o) => o.status == SupplierOrderStatus.draft)
                .toList();
            final processedAffected = affectedOrders
                .where((o) =>
                    o.status != SupplierOrderStatus.draft &&
                    o.status != SupplierOrderStatus.cancelled)
                .toList();

            // A) OCs procesadas afectadas → BLOQUEAR
            if (processedAffected.isNotEmpty) {
              if (!mounted) return;
              await CustomDialog.show(
                context: context,
                dialog: CustomDialog.confirmation(
                  icon: Icons.block_outlined,
                  iconColor: Colors.red.shade700,
                  title: 'Modificación no permitida',
                  contentText:
                      'Los productos modificados pertenecen a proveedores con '
                      'Órdenes de Compra activas '
                      '(${processedAffected.map((e) => e.orderNumber).join(', ')}). '
                      'Debe cancelar o finalizar esas órdenes antes de '
                      'modificar los productos asociados.',
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Entendido'),
                    ),
                  ],
                ),
              );
              return;
            }

            // B) Solo OCs en borrador afectadas → confirmación selectiva
            if (draftAffected.isNotEmpty) {
              if (!mounted) return;
              final confirmOc = await CustomDialog.show<bool>(
                context: context,
                dialog: CustomDialog.confirmation(
                  icon: Icons.warning_amber_rounded,
                  iconColor: Colors.amber.shade800,
                  title: 'Actualizar Cotización',
                  contentText:
                      'Al guardar las modificaciones, las siguientes Órdenes '
                      'de Compra en borrador pasarán a estatus "Cancelada" '
                      'porque sus productos fueron modificados:\n\n'
                      '${draftAffected.map((e) => '• ${e.orderNumber}').join('\n')}\n\n'
                      '¿Deseas continuar?',
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancelar'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Continuar'),
                    ),
                  ],
                ),
              );

              if (confirmOc != true) return;

              // Cancelar SOLO las OCs afectadas
              final idsToCancel = draftAffected.map((o) => o.id).toList();
              await repo.cancelDraftOrdersByIds(idsToCancel);
              ref.invalidate(linkedSupplierOrdersProvider(widget.quoteId!));
            }
          }
        }
      } catch (_) {}
    }

    if (!mounted) return;

    // 2. Diálogo preventivo si la cotización no está en borrador
    if (currentStatus != null && currentStatus != QuoteStatus.draft.dbValue) {
      final confirm =
          await CustomDialog.show<bool>(
            context: context,
            dialog: CustomDialog.confirmation(
              icon: Icons.warning_amber_rounded,
              title: 'Cambio a estatus Borrador',
              contentText:
                  'La cotización se encuentra en estatus "${QuoteStatus.fromDbValue(currentStatus).label}". Al guardar las modificaciones, pasará automáticamente a estatus Borrador. ¿Deseas continuar?',
              actions: [
                TextButton(
                  onPressed: () =>
                      Navigator.of(context, rootNavigator: true).pop(false),
                  child: const Text('Cancelar'),
                ),
                FilledButton(
                  onPressed: () =>
                      Navigator.of(context, rootNavigator: true).pop(true),
                  child: const Text('Guardar'),
                ),
              ],
            ),
          ) ??
          false;

      if (!confirm) return;
    }

    final success = await ref
        .read(createQuoteProvider.notifier)
        .createQuote(status: 'draft');

    if (success && mounted) {
      _isSavedSuccess = true;
      final savedQuote = ref.read(createQuoteProvider).quote;
      final quoteId = savedQuote?.id;
      ref.invalidate(paginatedQuotesListProvider);
      ref.invalidate(paginatedQuoteSearchProvider);

      ref
          .read(createQuoteProvider.notifier)
          .reset(clearPersistedDraft: true, quoteId: widget.quoteId);

      AppToast.info(
        context,
        message: 'Cotización guardada como Borrador',
      );

      if (quoteId != null) {
        ref.invalidate(viewQuoteProvider(quoteId));
        context.pushReplacement('/quotes/view/$quoteId');
      }
    }
  }
}
