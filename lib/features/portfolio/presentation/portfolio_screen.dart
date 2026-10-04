import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'widgets/dashboard_card.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:d_una_app/shared/widgets/user_profile_avatar.dart';
import 'package:d_una_app/shared/widgets/notification_badge_icon.dart';

class PortfolioScreen extends ConsumerWidget {
  const PortfolioScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: colors.surface,
      body: SafeArea(
        child: Column(
          children: [
            // Custom Fixed Header
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 16, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.menu),
                    onPressed: () {
                      Scaffold.of(context).openDrawer();
                    },
                  ),
                  Text(
                    'Portafolio',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontSize: 22,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: const [
                      NotificationBadgeIcon(),
                      SizedBox(width: 4),
                      UserProfileAvatar(),
                    ],
                  ),
                ],
              ),
            ),

            // Scrollable Content
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 40),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Section 1: Inventarios
                    Text(
                      'Productos',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        fontSize: 20,
                      ),
                    ),
                    const SizedBox(height: 16),
                    DashboardCard(
                      title: 'Propios',
                      subtitle: 'Los productos de mi inventario',
                      icon: const Icon(Symbols.inventory_2, weight: 100),
                      backgroundColor: colors.primary,
                      foregroundColor: colors.onPrimary,
                      onTap: () {
                        // Navigate to Own Inventory
                        context.go('/portfolio/own-inventory');
                      },
                    ),
                    const SizedBox(height: 16),
                    DashboardCard(
                      title: 'Proveedores',
                      subtitle: 'Inventario de mis proveedores o terceros',
                      icon: Icon(Symbols.warehouse, weight: 100),
                      backgroundColor: colors.tertiaryContainer,
                      foregroundColor: colors.onTertiaryContainer,
                      onTap: () => context.go('/portfolio/supplier-inventory'),
                    ),

                    const SizedBox(height: 32),

                    // Section 2: Servicios
                    Text(
                      'Servicios',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        fontSize: 20,
                      ),
                    ),
                    const SizedBox(height: 16),
                    DashboardCard(
                      title: 'Propios',
                      subtitle: 'Los servicios que ofrezco',
                      icon: Icon(Symbols.handyman, weight: 100),
                      backgroundColor: colors.secondary,
                      foregroundColor: colors.onSecondary,
                      onTap: () => context.go('/portfolio/own-services'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
