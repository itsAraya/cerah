import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/models/transaction_model.dart';
import '../../../../core/preferences/app_preferences_provider.dart';
import '../../../../core/providers/finance_providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/transaction_time_formatter.dart';

class RecentTransactionsSection extends ConsumerWidget {
  const RecentTransactionsSection({super.key});

  IconData _getCategoryIcon(String categoryId, String? iconName) {
    switch (categoryId) {
      case 'cat_makan':
        return Icons.restaurant_rounded;
      case 'cat_transport':
        return Icons.commute_rounded;
      case 'cat_belanja':
      case 'cat_kebutuhan':
        return Icons.shopping_bag_rounded;
      case 'cat_keluarga':
        return Icons.group_rounded;
      case 'cat_cicilan':
      case 'cat_tagihan':
        return Icons.receipt_long_rounded;
      case 'cat_gaji':
      case 'cat_income_lainnya':
        return Icons.payments_rounded;
      case 'cat_olahraga':
        return Icons.sports_tennis_rounded;
      case 'cat_hiburan':
        return Icons.movie_rounded;
      case 'cat_kesehatan':
        return Icons.medical_services_rounded;
      case 'cat_pendidikan':
        return Icons.school_rounded;
      case 'cat_lainnya':
        return Icons.more_horiz_rounded;
      case 'cat_bonus':
        return Icons.card_giftcard_rounded;
      case 'cat_piutang_masuk':
        return Icons.handshake_rounded;
    }
    switch (iconName) {
      case 'restaurant':
        return Icons.restaurant_rounded;
      case 'commute':
        return Icons.commute_rounded;
      case 'shopping_bag':
        return Icons.shopping_bag_rounded;
      case 'group':
        return Icons.group_rounded;
      case 'receipt_long':
        return Icons.receipt_long_rounded;
      case 'payments':
        return Icons.payments_rounded;
      case 'sports_tennis':
        return Icons.sports_tennis_rounded;
      case 'movie':
        return Icons.movie_rounded;
      case 'medical_services':
        return Icons.medical_services_rounded;
      case 'school':
        return Icons.school_rounded;
      case 'more_horiz':
        return Icons.more_horiz_rounded;
      case 'card_giftcard':
        return Icons.card_giftcard_rounded;
      case 'handshake':
        return Icons.handshake_rounded;
      default:
        return Icons.category_rounded;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(appPreferencesProvider);
    final strings = AppStrings.of(context);
    final palette = AppPalette.of(context);
    final transactionsAsync = ref.watch(recentTransactionsStreamProvider);
    final accountsAsync = ref.watch(accountsStreamProvider);
    final categoriesAsync = ref.watch(categoriesStreamProvider);
    final nowTimestamp = ref.watch(currentTimeProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          strings.recentTransactionsTitle,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: palette.textPrimary,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 12),
        transactionsAsync.when(
          data: (txList) {
            if (txList.isEmpty) {
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
                decoration: BoxDecoration(
                  color: palette.surfaceCard,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: palette.surfaceBorder),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.receipt_long_outlined,
                      size: 36,
                      color: palette.textMuted,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      strings.noTransactionsTitle,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      strings.noTransactionsSubtitle,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              );
            }

            final accountsById = {
              for (final a in accountsAsync.value ?? const []) a.id: a.name,
            };
            final categoryIconsById = {
              for (final c in categoriesAsync.value ?? const []) c.id: c.icon,
            };

            return ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: txList.length.clamp(0, 5),
              separatorBuilder: (context, index) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final tx = txList[index];
                final accountName =
                    accountsById[tx.accountId] ?? strings.fallbackAccount;
                final categoryIcon = categoryIconsById[tx.categoryId];
                return _buildTransactionTile(
                  tx,
                  accountName,
                  categoryIcon,
                  nowTimestamp,
                  palette,
                  strings,
                );
              },
            );
          },
          loading: () => const Center(
            child: Padding(
              padding: EdgeInsets.all(24.0),
              child: CircularProgressIndicator(),
            ),
          ),
          error: (e, _) => Text(
            strings.failedToLoadTransactions(e),
            style: TextStyle(color: palette.deficitAlert),
          ),
        ),
      ],
    );
  }

  Widget _buildTransactionTile(
    TransactionModel tx,
    String accountName,
    String? categoryIconName,
    int nowTimestamp,
    AppPalette palette,
    AppStrings strings,
  ) {
    final isIncome = tx.type == 'INCOME';
    final isTransfer = tx.type == 'TRANSFER';

    Color amountColor;
    String prefix;
    if (isIncome) {
      amountColor = palette.positiveIndicator;
      prefix = '+';
    } else if (isTransfer) {
      amountColor = palette.primaryAction;
      prefix = '⇄ ';
    } else {
      amountColor = palette.textPrimary;
      prefix = '-';
    }

    final fallbackTitle = isIncome
        ? strings.fallbackIncome
        : (isTransfer ? strings.fallbackTransfer : strings.fallbackExpense);
    final displayTitle = tx.merchantOrNote?.trim().isNotEmpty == true
        ? tx.merchantOrNote!.trim()
        : fallbackTitle;
    final formattedTime = TransactionTimeFormatter.formatTransactionTimestamp(
      timestampMs: tx.timestamp,
      nowTimestampMs: nowTimestamp,
      isEn: strings.isEn,
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: palette.surfaceCard,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: palette.surfaceBorder),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: isIncome
                  ? palette.positiveBackground
                  : palette.softContainer,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              _getCategoryIcon(tx.categoryId, categoryIconName),
              size: 20,
              color: isIncome
                  ? palette.positiveIndicator
                  : palette.softContainerText,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  displayTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: palette.backgroundCanvas,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        accountName,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: palette.textSecondary,
                        ),
                      ),
                    ),
                    if (tx.isPrimaryIncome)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: palette.positiveBackground,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          strings.primaryIncomeBadge,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: palette.positiveIndicator,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  formattedTime,
                  key: Key('tx_timestamp_${tx.id}'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: palette.textSecondary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 132),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                '$prefix${CurrencyFormatter.formatRupiah(tx.amount)}',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: amountColor,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
