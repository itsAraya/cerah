import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers/finance_providers.dart';
import 'widgets/bottom_action_dock.dart';
import 'widgets/hero_safe_to_spend_card.dart';
import 'widgets/home_header.dart';
import 'widgets/pockets_grid_section.dart';
import 'widgets/recent_transactions_section.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(accountsStreamProvider);
            ref.invalidate(pocketsStreamProvider);
            ref.invalidate(cycleSettingsStreamProvider);
            ref.invalidate(recentTransactionsStreamProvider);
          },
          child: const SingleChildScrollView(
            physics: AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(20, 16, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                HomeHeader(),
                SizedBox(height: 20),
                HeroSafeToSpendCard(),
                SizedBox(height: 20),
                PocketsGridSection(),
                SizedBox(height: 20),
                RecentTransactionsSection(),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: const BottomActionDock(),
    );
  }
}
