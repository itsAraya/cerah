import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/models/account_model.dart';
import '../../../../core/preferences/app_preferences_provider.dart';
import '../../../../core/providers/finance_providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/widgets/cerah_snackbar.dart';
import 'widgets/account_form_bottom_sheet.dart';
import 'widgets/reconcile_account_sheet.dart';

class AccountsScreen extends ConsumerWidget {
  const AccountsScreen({super.key});

  IconData _accountIcon(AccountModel account) {
    if (account.type == 'LIABILITY') {
      return Icons.credit_card_rounded;
    }
    final lower = account.name.toLowerCase();
    if (lower.contains('tunai') || lower.contains('cash')) {
      return Icons.payments_outlined;
    }
    if (lower.contains('bank') ||
        lower.contains('bri') ||
        lower.contains('bsi') ||
        lower.contains('bca') ||
        lower.contains('mandiri') ||
        lower.contains('bni') ||
        lower.contains('jago')) {
      return Icons.account_balance_rounded;
    }
    return Icons.account_balance_wallet_rounded;
  }

  Future<void> _handleSetDefault(
    BuildContext context,
    WidgetRef ref,
    AccountModel account,
  ) async {
    final strings = AppStrings.of(context);
    try {
      await ref.read(financeRepositoryProvider).setDefaultAccount(account.id);
      if (!context.mounted) return;
      showCerahSnackBar(
        context,
        message: strings.defaultAccountChangedSnackbar(account.name),
      );
    } catch (e) {
      if (!context.mounted) return;
      showCerahSnackBar(
        context,
        message: e.toString(),
        tone: CerahSnackBarTone.error,
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(appPreferencesProvider);
    final strings = AppStrings.of(context);
    final palette = AppPalette.of(context);
    final accountsAsync = ref.watch(accountsStreamProvider);

    return Scaffold(
      extendBody: true,
      backgroundColor: palette.backgroundCanvas,
      appBar: AppBar(
        title: Text(
          strings.accountsScreenTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: accountsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Text(
              strings.failedToLoadAccounts(err),
              textAlign: TextAlign.center,
              style: TextStyle(color: palette.deficitAlert),
            ),
          ),
        ),
        data: (accounts) {
          final liquidAccounts =
              accounts.where((a) => a.type == 'LIQUID').toList();
          final liabilityAccounts =
              accounts.where((a) => a.type == 'LIABILITY').toList();

          final totalLiquid = liquidAccounts.fold<int>(
            0,
            (sum, a) => sum + a.balance,
          );
          final totalLiability = liabilityAccounts.fold<int>(
            0,
            (sum, a) => sum + a.balance,
          );

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 120),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSummaryCard(
                  totalLiquid: totalLiquid,
                  totalLiability: totalLiability,
                  palette: palette,
                  strings: strings,
                ),
                const SizedBox(height: 20),

                // Seksi LIQUID
                _buildSectionHeader(
                  title: strings.liquidAccountsSectionTitle,
                  count: liquidAccounts.length,
                  palette: palette,
                ),
                const SizedBox(height: 10),
                if (liquidAccounts.isEmpty)
                  _buildEmptySectionCard(
                    message: strings.noLiquidAccountsLabel,
                    palette: palette,
                  )
                else
                  ...liquidAccounts.map(
                    (acc) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _buildAccountCard(
                        context: context,
                        ref: ref,
                        account: acc,
                        palette: palette,
                        strings: strings,
                      ),
                    ),
                  ),

                const SizedBox(height: 14),

                // Seksi LIABILITY
                _buildSectionHeader(
                  title: strings.liabilityAccountsSectionTitle,
                  count: liabilityAccounts.length,
                  palette: palette,
                ),
                const SizedBox(height: 10),
                if (liabilityAccounts.isEmpty)
                  _buildEmptySectionCard(
                    message: strings.noLiabilityAccountsLabel,
                    palette: palette,
                  )
                else
                  ...liabilityAccounts.map(
                    (acc) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _buildAccountCard(
                        context: context,
                        ref: ref,
                        account: acc,
                        palette: palette,
                        strings: strings,
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
      bottomNavigationBar: ColoredBox(
        color: Colors.transparent,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
            child: Container(
              width: double.infinity,
              height: 52,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadii.control),
                boxShadow: [
                  BoxShadow(
                    color: palette.primaryAction.withValues(
                      alpha: palette.isDark ? 0.34 : 0.26,
                    ),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: FilledButton.icon(
                key: const Key('btn_add_account'),
                onPressed: () => showAccountFormBottomSheet(context),
                icon: const Icon(Icons.add_rounded, size: 20),
                label: Text(strings.addAccountButton),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryCard({
    required int totalLiquid,
    required int totalLiability,
    required AppPalette palette,
    required AppStrings strings,
  }) {
    return Container(
      key: const Key('accounts_summary_card'),
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: palette.surfaceCard,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: palette.surfaceBorder),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.account_balance_wallet_outlined,
                      size: 15,
                      color: palette.primaryAction,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        strings.totalLiquidAssetsLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: palette.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    CurrencyFormatter.formatRupiah(totalLiquid),
                    key: const Key('accounts_total_liquid_value'),
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: totalLiquid < 0
                          ? palette.deficitAlert
                          : palette.primaryAction,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 1,
            height: 44,
            margin: const EdgeInsets.symmetric(horizontal: 12),
            color: palette.surfaceBorder,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.credit_card_rounded,
                      size: 15,
                      color: totalLiability > 0
                          ? palette.deficitAlert
                          : palette.warningIndicator,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        strings.totalLiabilityDebtLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: palette.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    CurrencyFormatter.formatRupiah(totalLiability),
                    key: const Key('accounts_total_liability_value'),
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: totalLiability > 0
                          ? palette.deficitAlert
                          : palette.textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader({
    required String title,
    required int count,
    required AppPalette palette,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: palette.textPrimary,
              letterSpacing: -0.2,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
          decoration: BoxDecoration(
            color: palette.softContainer,
            borderRadius: BorderRadius.circular(100),
          ),
          child: Text(
            '$count',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: palette.softContainerText,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEmptySectionCard({
    required String message,
    required AppPalette palette,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surfaceCard,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: palette.surfaceBorder),
      ),
      child: Text(
        message,
        style: TextStyle(
          fontSize: 12.5,
          color: palette.textSecondary,
        ),
      ),
    );
  }

  Widget _buildAccountCard({
    required BuildContext context,
    required WidgetRef ref,
    required AccountModel account,
    required AppPalette palette,
    required AppStrings strings,
  }) {
    final isLiability = account.type == 'LIABILITY';
    final iconBg = isLiability
        ? palette.warningBackground
        : (account.isDefaultPayment
            ? palette.softContainer
            : palette.backgroundCanvas);
    final iconFg = isLiability
        ? palette.warningIndicator
        : (account.isDefaultPayment
            ? palette.softContainerText
            : palette.primaryAction);

    final balanceColor = isLiability
        ? (account.balance > 0 ? palette.deficitAlert : palette.textPrimary)
        : (account.balance < 0 ? palette.deficitAlert : palette.textPrimary);

    return Container(
      key: Key('account_card_${account.id}'),
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surfaceCard,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: palette.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  _accountIcon(account),
                  size: 20,
                  color: iconFg,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            account.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: palette.textPrimary,
                            ),
                          ),
                        ),
                        if (account.isDefaultPayment) ...[
                          const SizedBox(width: 6),
                          Container(
                            key: Key('default_badge_${account.id}'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: palette.positiveBackground,
                              borderRadius: BorderRadius.circular(100),
                            ),
                            child: Text(
                              strings.defaultAccountBadge,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: palette.positiveIndicator,
                              ),
                            ),
                          ),
                        ] else if (isLiability) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: palette.warningBackground,
                              borderRadius: BorderRadius.circular(100),
                            ),
                            child: Text(
                              strings.liabilityAccountBadge,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: palette.warningText,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        CurrencyFormatter.formatRupiah(account.balance),
                        key: Key('account_balance_${account.id}'),
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: balanceColor,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildActionPill(
                key: Key('btn_reconcile_account_${account.id}'),
                icon: Icons.tune_rounded,
                label: strings.reconcileBalanceButton,
                backgroundColor: palette.softContainer,
                foregroundColor: palette.softContainerText,
                onTap: () => showReconcileAccountSheet(
                  context,
                  account: account,
                ),
              ),
              _buildActionPill(
                key: Key('btn_edit_account_${account.id}'),
                icon: Icons.edit_outlined,
                label: strings.editAccountButton,
                backgroundColor: palette.backgroundCanvas,
                foregroundColor: palette.textPrimary,
                onTap: () => showAccountFormBottomSheet(
                  context,
                  account: account,
                ),
              ),
              if (!isLiability && !account.isDefaultPayment)
                _buildActionPill(
                  key: Key('btn_set_default_account_${account.id}'),
                  icon: Icons.star_outline_rounded,
                  label: strings.setDefaultAccountButton,
                  backgroundColor: palette.positiveBackground,
                  foregroundColor: palette.positiveIndicator,
                  onTap: () => _handleSetDefault(context, ref, account),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActionPill({
    required Key key,
    required IconData icon,
    required String label,
    required Color backgroundColor,
    required Color foregroundColor,
    required VoidCallback onTap,
  }) {
    return Material(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(100),
      child: InkWell(
        key: key,
        onTap: onTap,
        borderRadius: BorderRadius.circular(100),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: foregroundColor),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: foregroundColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
