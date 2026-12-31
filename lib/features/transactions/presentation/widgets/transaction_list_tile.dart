import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/models/transaction_model.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/transaction_time_formatter.dart';

/// Pemetaan ikon kategori terpusat untuk `RecentTransactionsSection`,
/// `TransactionHistoryScreen`, dan `TransactionDetailSheet`.
IconData resolveTransactionCategoryIcon(
  String categoryId,
  String? iconName, {
  String? txType,
}) {
  if (txType == 'TRANSFER') {
    return Icons.swap_horiz_rounded;
  }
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

class TransactionListTile extends StatelessWidget {
  final TransactionModel transaction;
  final String accountName;
  final String? destinationAccountName;
  final String? pocketName;
  final String? categoryIconName;
  final int nowTimestamp;
  final bool timeOnly;
  final VoidCallback? onTap;

  const TransactionListTile({
    super.key,
    required this.transaction,
    required this.accountName,
    this.destinationAccountName,
    this.pocketName,
    this.categoryIconName,
    required this.nowTimestamp,
    this.timeOnly = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final strings = AppStrings.of(context);
    final isIncome = transaction.type == 'INCOME';
    final isTransfer = transaction.type == 'TRANSFER';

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
    final displayTitle = transaction.merchantOrNote?.trim().isNotEmpty == true
        ? transaction.merchantOrNote!.trim()
        : fallbackTitle;

    final formattedTime = timeOnly
        ? TransactionTimeFormatter.formatTimeOnly(transaction.timestamp)
        : TransactionTimeFormatter.formatTransactionTimestamp(
            timestampMs: transaction.timestamp,
            nowTimestampMs: nowTimestamp,
            isEn: strings.isEn,
          );

    final accountBadgeLabel = (isTransfer &&
            destinationAccountName != null &&
            destinationAccountName!.isNotEmpty)
        ? '$accountName → $destinationAccountName'
        : accountName;

    return Material(
      color: palette.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.card),
        side: BorderSide(color: palette.surfaceBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('tx_tile_${transaction.id}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
                  resolveTransactionCategoryIcon(
                    transaction.categoryId,
                    categoryIconName,
                    txType: transaction.type,
                  ),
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
                    if (transaction.note?.trim().isNotEmpty == true) ...[
                      const SizedBox(height: 2),
                      Text(
                        transaction.note!.trim(),
                        key: Key('tx_note_${transaction.id}'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: palette.textSecondary,
                        ),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: palette.backgroundCanvas,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            accountBadgeLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: palette.textSecondary,
                            ),
                          ),
                        ),
                        if (pocketName != null && pocketName!.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: palette.softContainer,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              pocketName!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: palette.softContainerText,
                              ),
                            ),
                          ),
                        if (transaction.location?.trim().isNotEmpty == true)
                          Container(
                            key: Key('tx_location_${transaction.id}'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: palette.backgroundCanvas,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.location_on_outlined,
                                  size: 10,
                                  color: palette.primaryAction,
                                ),
                                const SizedBox(width: 2),
                                Flexible(
                                  child: Text(
                                    transaction.location!.trim(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: palette.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (transaction.isPrimaryIncome)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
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
                      key: Key('tx_timestamp_${transaction.id}'),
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
                    '$prefix${CurrencyFormatter.formatRupiah(transaction.amount)}',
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
        ),
      ),
    );
  }
}
