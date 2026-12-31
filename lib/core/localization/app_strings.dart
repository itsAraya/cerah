import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../preferences/app_preferences_provider.dart';

class AppStrings {
  final Locale locale;

  const AppStrings(this.locale);

  bool get isEn => locale.languageCode == 'en';

  static const AppStrings id = AppStrings(Locale('id'));
  static const AppStrings en = AppStrings(Locale('en'));

  static const List<Locale> supportedLocales = [
    Locale('id'),
    Locale('en'),
  ];

  static final List<LocalizationsDelegate<dynamic>> localizationsDelegates = [
    const AppStringsDelegate(),
    ...GlobalMaterialLocalizations.delegates,
  ];

  static AppStrings forLocale(Locale locale) {
    return locale.languageCode == 'en' ? en : id;
  }

  /// Mengambil instance [AppStrings] dari [Localizations] atau [ProviderScope].
  /// Default ke Bahasa Indonesia (`id`) apabila aplikasi di-mount di dalam
  /// `MaterialApp` sederhana pada widget test tanpa konfigurasi delegasi lokalisasi.
  static AppStrings of(BuildContext context) {
    try {
      final container = ProviderScope.containerOf(context, listen: false);
      final prefLocale = container.read(appPreferencesProvider).locale;
      if (prefLocale.languageCode == 'en') {
        return en;
      }
    } catch (_) {
      // Abaikan jika berada di luar ProviderScope
    }
    final localized = Localizations.of<AppStrings>(context, AppStrings);
    if (localized != null && localized.isEn) {
      return en;
    }
    return id;
  }

  // ===========================================================================
  // HOME HEADER
  // ===========================================================================
  String get appName => 'Cerah';
  String get analyticsTooltip =>
      isEn ? 'Analytics & Projections' : 'Analitik & Proyeksi';
  String get cycleSettingsTooltip =>
      isEn ? 'Settings' : 'Pengaturan Siklus';

  String cycleDayBadge(int currentDay, int duration, int remaining) => isEn
      ? 'Day $currentDay/$duration • ${remaining}d left'
      : 'Hari $currentDay/$duration • Sisa $remaining hr';

  String cycleDayPrimaryLabel(int currentDay, int duration) =>
      isEn ? 'Day $currentDay/$duration' : 'Hari $currentDay/$duration';

  String cycleRemainingSecondaryLabel(int remaining) =>
      isEn ? '${remaining}d left' : 'Sisa $remaining hr';

  // ===========================================================================
  // HERO SAFE-TO-SPEND CARD
  // ===========================================================================
  String get budgetDeficitTitle =>
      isEn ? 'BUDGET DEFICIT' : 'DEFISIT ANGGARAN';
  String get safeToSpendTitle =>
      isEn ? 'Safe-to-Spend' : 'Uang Bebas Pakai';
  String get checkPocketBadge =>
      isEn ? 'CHECK POCKETS' : 'PERIKSA POCKET';
  String get safeBadge => isEn ? 'SAFE' : 'AMAN';

  String dailySafeLimit(String formattedAmount) => isEn
      ? 'Today\'s safe limit: $formattedAmount / day'
      : 'Batas aman hari ini: $formattedAmount / hari';

  String receivablesAdvance(String formattedAmount) => isEn
      ? 'Friend receivables: +$formattedAmount'
      : 'Dana talangan (piutang): +$formattedAmount';

  String effectiveTotalMoney(String formattedAmount) => isEn
      ? 'Your total effective funds: $formattedAmount'
      : 'Total hak uangmu: $formattedAmount';

  String totalBankBalance(String formattedAmount) => isEn
      ? 'Total Liquid Balance: $formattedAmount'
      : 'Total Saldo Bank: $formattedAmount';

  String lockedInPockets(String formattedAmount) => isEn
      ? 'Locked in Pockets: $formattedAmount'
      : 'Terkunci di Pocket: $formattedAmount';

  String failedToLoadBalance(Object error) => isEn
      ? 'Failed to load balance: $error'
      : 'Gagal memuat saldo: $error';

  // ===========================================================================
  // POCKETS GRID & HELPERS
  // ===========================================================================
  String get pocketsSectionTitle => isEn ? 'Pockets' : 'Kantong';
  String get noActivePocketsTitle =>
      isEn ? 'No Active Pockets Yet' : 'Belum Ada Pocket Aktif';
  String get noActivePocketsSubtitle => isEn
      ? 'Create budget envelopes to lock recurring commitments so your safe-to-spend stays honest.'
      : 'Buat amplop anggaran untuk mengunci kewajiban rutin agar saldo bebas pakai selalu jujur.';
  String get addPocketButton => isEn ? 'Add Pocket' : 'Tambah Pocket';

  String activeReceivableStatus(String formattedAmount) => isEn
      ? 'Active receivable: $formattedAmount'
      : 'Piutang aktif: $formattedAmount';

  String debtPayableStatus(String lockedAmount, String remainingAmount) => isEn
      ? 'Locked $lockedAmount / Left $remainingAmount'
      : 'Terkunci $lockedAmount / Sisa $remainingAmount';

  String failedToLoadPockets(Object error) => isEn
      ? 'Failed to load pockets: $error'
      : 'Gagal memuat pocket: $error';

  String get badgeAccrual => isEn ? 'Accrual' : 'Akrual';
  String get badgeMyDebt => isEn ? 'My Debt' : 'Hutangku';
  String get badgeReceivable => isEn ? 'Receivable' : 'Piutang';

  String pocketIconLabel(String key, String fallback) {
    if (!isEn) return fallback;
    switch (key) {
      case 'family_restroom':
        return 'Family';
      case 'credit_card':
        return 'PayLater';
      case 'savings':
        return 'Savings';
      case 'build':
        return 'Service';
      case 'home':
        return 'Rent/Home';
      case 'flight':
        return 'Vacation';
      case 'school':
        return 'Education';
      case 'handshake':
        return 'Loan';
      case 'wallet':
        return 'Other';
      default:
        return fallback;
    }
  }

  String pocketBehaviorLabel(String value, String fallback) {
    if (!isEn) return fallback;
    switch (value) {
      case 'FIXED_COMMITMENT':
        return 'Fixed Commitment';
      case 'INSTALLMENT_RESERVE':
        return 'PayLater Reserve';
      case 'SINKING_FUND':
        return 'Sinking Fund';
      case 'SPENDING_CAP':
        return 'Spending Cap';
      case 'DEBT_PAYABLE':
        return 'My Debt';
      case 'DEBT_RECEIVABLE':
        return 'Friend Receivable';
      default:
        return fallback;
    }
  }

  String pocketRuleLabel(String value, String fallback) {
    if (!isEn) return fallback;
    switch (value) {
      case 'AUTO_BY_CYCLE':
        return 'Auto by Cycle';
      case 'CUSTOM_PERCENTAGE':
        return 'Custom %';
      case 'FIXED_PER_INCOME':
        return 'Fixed Amount';
      default:
        return fallback;
    }
  }

  // ===========================================================================
  // RECENT TRANSACTIONS & BOTTOM DOCK & SHARE INTAKE
  // ===========================================================================
  String get recentTransactionsTitle =>
      isEn ? 'Recent Transactions' : 'Transaksi Terakhir';
  String get noTransactionsTitle =>
      isEn ? 'No Transactions Yet' : 'Belum Ada Transaksi';
  String get noTransactionsSubtitle => isEn
      ? 'Record your daily income or expenses using the button below.'
      : 'Catat pemasukan atau pengeluaran harianmu dengan tombol di bawah.';
  String get fallbackIncome => isEn ? 'Income' : 'Pemasukan';
  String get fallbackTransfer => 'Transfer';
  String get fallbackExpense => isEn ? 'Expense' : 'Pengeluaran';
  String get fallbackAccount => isEn ? 'Account' : 'Akun';
  String get primaryIncomeBadge =>
      isEn ? 'Primary Income' : 'Pemasukan Utama';
  String failedToLoadTransactions(Object error) => isEn
      ? 'Failed to load transactions: $error'
      : 'Gagal memuat transaksi: $error';

  String get recordButton => isEn ? 'Record' : 'Catat';
  String get scanReceiptTooltip => isEn ? 'Scan Receipt' : 'Scan Struk';
  String get processingSharedReceipt => isEn
      ? 'Processing shared receipt...'
      : 'Memproses struk yang dibagikan...';
  String get sharedReceiptUnreadableError => isEn
      ? 'Could not read amount or merchant from the shared receipt. Make sure the image is clear.'
      : 'Gagal membaca nominal atau nama merchant dari struk yang dibagikan. Pastikan gambar cukup jelas.';
  String get sharedReceiptGenericError => isEn
      ? 'Failed to process shared receipt. Make sure the receipt image is clear.'
      : 'Gagal memproses struk yang dibagikan. Pastikan gambar struk cukup jelas.';

  String categoryDisplayName(String categoryId, String fallbackName) {
    if (!isEn) return fallbackName;
    switch (categoryId) {
      case 'cat_makan':
        return 'Food & Snacks';
      case 'cat_transport':
        return 'Transport';
      case 'cat_belanja':
        return 'Shopping';
      case 'cat_keluarga':
        return 'Family';
      case 'cat_cicilan':
        return 'Installments';
      case 'cat_gaji':
        return 'Salary';
      case 'cat_olahraga':
        return 'Sports & Hobbies';
      case 'cat_hiburan':
        return 'Entertainment';
      case 'cat_kebutuhan':
        return 'Daily Needs';
      case 'cat_tagihan':
        return 'Bills & Utilities';
      case 'cat_kesehatan':
        return 'Health';
      case 'cat_pendidikan':
        return 'Education';
      case 'cat_lainnya':
        return 'Others';
      case 'cat_bonus':
        return 'Bonus & Gifts';
      case 'cat_piutang_masuk':
        return 'Receivable Settlement';
      case 'cat_income_lainnya':
        return 'Other Income';
      default:
        return fallbackName;
    }
  }

  // ===========================================================================
  // QUICK-ADD TRANSACTION SHEET
  // ===========================================================================
  String get quickAddTitle => isEn ? 'Record Transaction' : 'Catat Transaksi';
  String get closeTooltip => isEn ? 'Close' : 'Tutup';
  String get tabExpense => isEn ? 'Expense' : 'Pengeluaran';
  String get tabIncome => isEn ? 'Income' : 'Pemasukan';
  String get tabTransfer => 'Transfer';

  String get noteLabel => isEn ? 'Merchant / Note' : 'Tujuan / Catatan';
  String get noteHintIncome => isEn
      ? 'e.g. Biweekly allowance / Initial balance'
      : 'Contoh: Kiriman 14-harian / Saldo Awal';
  String get noteHintTransfer => isEn
      ? 'e.g. Pay Shopee PayLater / Wallet transfer'
      : 'Contoh: Bayar Shopee PayLater / Pindah Saldo';
  String get noteHintExpense => isEn
      ? 'e.g. Coffee, Lunch, Fuel'
      : 'Contoh: Tahu Walik, Kopi, Bensin';

  String get transactionTimeNowPrefix => isEn ? 'Now' : 'Sekarang';
  String get transactionTimeResetTooltip =>
      isEn ? 'Reset to current time' : 'Kembali ke sekarang';

  String get primaryIncomeSwitchTitle =>
      isEn ? 'Primary Income / Reset Cycle' : 'Pemasukan Utama / Reset Siklus';
  String get primaryIncomeReceivableSub => isEn
      ? 'Friend debt repayment automatically does not reset the cycle.'
      : 'Pelunasan piutang dari teman otomatis tidak me-reset siklus.';
  String get primaryIncomeActiveSub => isEn
      ? 'Resets active cycle and automatically deducts obligation pockets.'
      : 'Me-reset siklus aktif dan memotong jatah pocket kewajiban otomatis.';
  String get primaryIncomeInactiveSub => isEn
      ? 'Recorded as initial or extra income without resetting the cycle.'
      : 'Dicatat sebagai saldo awal / tambahan tanpa reset siklus.';

  String get categoryLabel => isEn ? 'Category' : 'Kategori';
  String get fromAccountLabel =>
      isEn ? 'From Account (Source)' : 'Dari Akun (Sumber Dana)';
  String get toIncomeAccountLabel =>
      isEn ? 'Deposit to Account' : 'Masuk ke Akun';
  String get paymentAccountLabel =>
      isEn ? 'Payment Account' : 'Akun Pembayaran';

  String get payLaterAccrualInfo => isEn
      ? 'PayLater purchases automatically lock cash in the PayLater Reserve pocket to keep your safe-to-spend honest.'
      : 'Belanja PayLater otomatis mengunci dana tunai di pocket Cadangan PayLater agar saldo bebas pakai tetap jujur.';

  String get toDestinationAccountLabel =>
      isEn ? 'To Destination Account / Pay PayLater' : 'Ke Akun Tujuan / Bayar PayLater';
  String liabilityDebtLabel(String name, String formattedBalance) => isEn
      ? '$name (Debt $formattedBalance)'
      : '$name (Utang $formattedBalance)';

  String get incomePurposeLabel =>
      isEn ? 'Income Purpose' : 'Tujuan Pemasukan';
  String get mainPocketRegularChip =>
      isEn ? 'Main Pocket / Regular' : 'Main Pocket / Biasa';
  String repaymentChipLabel(String name, String formattedAmount) => isEn
      ? 'Repayment: $name ($formattedAmount)'
      : 'Pelunasan: $name ($formattedAmount)';

  String get sourcePocketLabel => isEn ? 'Source Pocket' : 'Sumber Pocket';
  String get saveTransactionButton =>
      isEn ? 'Save Transaction' : 'Simpan Transaksi';

  String pocketChipAdvance(String name, String formattedAmount) => isEn
      ? '$name • Advance ($formattedAmount)'
      : '$name • Nalangin ($formattedAmount)';
  String pocketChipPayDebt(String name, String formattedAmount) => isEn
      ? '$name • Pay Debt (Left $formattedAmount)'
      : '$name • Bayar Hutang (Sisa $formattedAmount)';

  String get amountRequiredError => isEn
      ? 'Enter a Rupiah amount greater than Rp 0.'
      : 'Masukkan nominal Rupiah lebih dari Rp 0.';
  String get selectAccountError => isEn
      ? 'Please select an account first.'
      : 'Pilih akun terlebih dahulu.';
  String get accountNotFoundError =>
      isEn ? 'Account not found.' : 'Akun tidak ditemukan.';
  String get sameTransferAccountError => isEn
      ? 'Source and destination accounts cannot be the same.'
      : 'Akun asal dan akun tujuan tidak boleh sama.';
  String get destAccountNotFoundError => isEn
      ? 'Destination account not found.'
      : 'Akun tujuan tidak ditemukan.';
  String transactionSavedSnackbar(String formattedAmount) => isEn
      ? 'Transaction $formattedAmount recorded'
      : 'Transaksi $formattedAmount berhasil dicatat';
  String transactionSaveFailed(Object error) => isEn
      ? 'Failed to save transaction: $error'
      : 'Gagal menyimpan transaksi: $error';

  // ===========================================================================
  // POCKET FORM BOTTOM SHEET
  // ===========================================================================
  String get editPocketTitle => 'Edit Pocket';
  String get addNewPocketTitle =>
      isEn ? 'Add New Pocket' : 'Tambah Pocket Baru';
  String get pocketNameLabel => isEn ? 'Pocket Name' : 'Nama Pocket';
  String get pocketNameHint => isEn
      ? 'e.g. Kirim Kakak, Laptop Service'
      : 'Contoh: Kirim Kakak, Servis Laptop';
  String get chooseIconLabel => isEn ? 'Choose Icon' : 'Pilih Ikon';
  String get envelopeTypeLabel => isEn ? 'Envelope Type' : 'Jenis Amplop';
  String get currentReceivableLabel => isEn
      ? 'Current Receivable / Advance Amount'
      : 'Nominal Piutang / Talangan Saat Ini';
  String get receivableHint => isEn
      ? '0 (Leave empty if advancing later)'
      : '0 (Kosongkan jika baru akan menalangi)';
  String get totalRemainingMyDebtLabel =>
      isEn ? 'Total / Remaining Debt' : 'Total / Sisa Hutangku';
  String get budgetTargetLabel => isEn ? 'Budget Target' : 'Target Anggaran';
  String get lockNowLabel =>
      isEn ? 'Funds Locked Now' : 'Dana Dikunci Sekarang';
  String get lockedFundsLabel => isEn ? 'Locked Funds' : 'Dana Terkunci';
  String get initialLockOptionalLabel =>
      isEn ? 'Initial Lock (Optional)' : 'Kunci Awal (Opsional)';
  String get lockFullAction => isEn ? 'Lock Full' : 'Kunci Penuh';

  String deficitWarningBanner(String formattedProjected) => isEn
      ? 'Warning: Safe-to-Spend will become $formattedProjected (Deficit).'
      : 'Perhatian: Uang Bebas Pakai akan menjadi $formattedProjected (Defisit).';

  String get autoDeductionRuleLabel =>
      isEn ? 'Auto-Deduction Rule' : 'Aturan Potongan Otomatis';
  String get customPercentageLabel => isEn
      ? 'Deduction Percentage per Income (1–100%)'
      : 'Persentase Potongan per Pemasukan (1–100%)';
  String get customPercentageHint => isEn ? 'e.g. 50' : 'Contoh: 50';
  String get fixedPerIncomeLabel => isEn
      ? 'Fixed Amount per Primary Income'
      : 'Nominal Tetap per Pemasukan Utama';
  String get fixedPerIncomeHint => isEn ? 'e.g. 100.000' : 'Contoh: 100.000';

  String get pocketNameRequiredError =>
      isEn ? 'Pocket name is required.' : 'Nama pocket wajib diisi.';
  String get customPercentageRangeError => isEn
      ? 'Custom percentage must be between 1 and 100%.'
      : 'Persentase kustom harus berada di antara 1 sampai 100%.';
  String get fixedPerIncomeRangeError => isEn
      ? 'Fixed amount per income must be greater than Rp 0.'
      : 'Nominal tetap per pemasukan harus lebih dari Rp 0.';

  String get saveChangesButton =>
      isEn ? 'Save Changes' : 'Simpan Perubahan';
  String get savePocketButton => isEn ? 'Save Pocket' : 'Simpan Pocket';
  String get deactivateButton => isEn ? 'Deactivate' : 'Nonaktifkan';
  String get deleteButton => isEn ? 'Delete' : 'Hapus';
  String get cancelButton => isEn ? 'Cancel' : 'Batal';
  String get deletePocketDialogTitle =>
      isEn ? 'Delete Pocket?' : 'Hapus Pocket?';
  String deletePocketDialogBody(String name, String formattedAmount) => isEn
      ? 'Pocket "$name" will be permanently deleted. Locked funds of $formattedAmount will return to Safe-to-Spend.'
      : 'Pocket "$name" akan dihapus permanen. Dana terkunci sebesar $formattedAmount akan kembali ke Uang Bebas Pakai.';
  String pocketUpdatedSnackbar(String name) => isEn
      ? 'Pocket "$name" updated'
      : 'Pocket "$name" berhasil diperbarui';
  String pocketCreatedSnackbar(String name) => isEn
      ? 'Pocket "$name" added'
      : 'Pocket "$name" berhasil ditambahkan';
  String pocketDeactivatedSnackbar(String name) => isEn
      ? 'Pocket "$name" deactivated'
      : 'Pocket "$name" dinonaktifkan';
  String pocketDeletedSnackbar(String name) => isEn
      ? 'Pocket "$name" deleted'
      : 'Pocket "$name" dihapus';

  // ===========================================================================
  // CYCLE & APP SETTINGS SCREEN + LIVE SIMULATION
  // ===========================================================================
  String get settingsScreenTitle =>
      isEn ? 'Settings' : 'Pengaturan Siklus';
  String get appearanceSectionTitle =>
      isEn ? 'Appearance & Theme' : 'Tampilan & Tema';
  String get appearanceSectionSubtitle => isEn
      ? 'Choose your preferred Blue Sky theme mode'
      : 'Pilih mode warna Blue Sky yang nyaman di mata';
  String get themeLightLabel => isEn ? 'Light' : 'Terang';
  String get themeDarkLabel => isEn ? 'Dark' : 'Gelap';
  String get themeSystemLabel => isEn ? 'System' : 'Ikuti Perangkat';

  String get languageSectionTitle =>
      isEn ? 'Language' : 'Bahasa';
  String get languageSectionSubtitle => isEn
      ? 'Switch app language instantly without restart'
      : 'Ubah bahasa aplikasi secara instan tanpa restart';
  String get langIndonesianLabel => 'Indonesia';
  String get langEnglishLabel => 'English';

  String get incomeCycleDurationTitle =>
      isEn ? 'Income Cycle Duration' : 'Durasi Siklus Pemasukan';
  String get incomeCycleDurationSubtitle => isEn
      ? 'Determines daily spending limit & auto-deduction ratio'
      : 'Menentukan batas belanja harian & rasio potong otomatis';
  String get preset14Days => isEn ? '14 Days' : '14 Hari';
  String get preset14Sub => '50% target';
  String get preset30Days => isEn ? '30 Days' : '30 Hari';
  String get preset30Sub => '100% target';
  String get customDurationLabel =>
      isEn ? 'Or enter custom duration' : 'Atau masukkan durasi kustom';
  String get customDurationHint => isEn ? 'e.g. 23' : 'Contoh: 23';
  String get daysUnit => isEn ? 'Days' : 'Hari';
  String get durationEmptyError => isEn
      ? 'Cycle duration is required (1–365 days)'
      : 'Durasi siklus wajib diisi (1–365 hari)';
  String get durationRangeError => isEn
      ? 'Enter a number between 1 and 365 days'
      : 'Masukkan angka antara 1 sampai 365 hari';
  String activeAutoRatioInfo(int days, String ratioDesc) {
    if (isEn) {
      final localizedRatio = ratioDesc.replaceAll('dari target', 'of target');
      return 'Active auto ratio ($days days): $localizedRatio per income.';
    }
    return 'Rasio otomatis aktif ($days hari): $ratioDesc per pemasukan.';
  }

  String get cycleTriggerModeTitle =>
      isEn ? 'Cycle Trigger Mode' : 'Mode Pemicu Siklus';
  String get cycleTriggerModeSubtitle => isEn
      ? 'Choose when a new cycle period starts'
      : 'Pilih kapan rentang siklus baru mulai dihitung';
  String get eventDrivenTitle => isEn
      ? 'Income-Driven (Event-Driven)'
      : 'Berbasis Pemasukan (Event-Driven)';
  String get eventDrivenSubtitle => isEn
      ? 'Cycle resets whenever primary income is recorded. Ideal for flexible paydays.'
      : 'Siklus langsung di-reset setiap pemasukan utama dicatat. Cocok untuk jadwal gajian fleksibel.';
  String get fixedDateTitle => isEn
      ? 'Monthly Fixed Date (Fixed Date)'
      : 'Tanggal Tetap Bulanan (Fixed Date)';
  String get fixedDateSubtitle => isEn
      ? 'Cycle always follows a fixed payday every month.'
      : 'Siklus selalu mengikuti tanggal gajian tetap tiap bulan.';
  String get fixedDayPickerLabel =>
      isEn ? 'Fixed Payday (1–31)' : 'Tanggal Gajian Tetap (1–31)';
  String fixedDayItem(int day) =>
      isEn ? 'Day $day of every month' : 'Tanggal $day setiap bulan';
  String shortMonthNote(int day) => isEn
      ? 'In shorter months (like February 28/29 or April 30), day $day automatically adjusts to the last day of that month.'
      : 'Pada bulan pendek (seperti Februari 28/29 hari atau April 30 hari), tanggal $day otomatis disesuaikan ke hari terakhir bulan tersebut.';
  String get saveCycleSettingsButton =>
      isEn ? 'Save Cycle Settings' : 'Simpan Pengaturan Siklus';
  String cycleSavedFixedSnackbar(int days, int fixedDay) => isEn
      ? '$days-day cycle (Day $fixedDay) saved'
      : 'Siklus $days hari (Tanggal $fixedDay) disimpan';
  String cycleSavedEventSnackbar(int days) => isEn
      ? '$days-day cycle (Income-Driven) saved'
      : 'Siklus $days hari (Berbasis Pemasukan) disimpan';
  String failedToSaveSettings(Object error) => isEn
      ? 'Failed to save settings: $error'
      : 'Gagal menyimpan pengaturan: $error';
  String failedToLoadCycleSettings(Object error) => isEn
      ? 'Failed to load cycle settings: $error'
      : 'Gagal memuat pengaturan siklus: $error';

  String get liveSimulationTitle =>
      isEn ? 'Live Deduction Simulation' : 'Simulasi Potongan Langsung';
  String get liveSimulationSubtitle => isEn
      ? 'Estimated auto-deduction per primary income'
      : 'Estimasi potong otomatis tiap pemasukan utama';
  String daysPill(int days) => isEn ? '$days Days' : '$days Hari';
  String get noObligationPocketsTitle => isEn
      ? 'No Active Obligation Pockets'
      : 'Belum Ada Pocket Kewajiban Aktif';
  String get noObligationPocketsSubtitle => isEn
      ? 'Create a Fixed Commitment or Sinking Fund pocket on Home to preview auto-deductions per income.'
      : 'Buat pocket Kewajiban Tetap atau Dana Tujuan di Beranda untuk melihat simulasi potongan otomatis per pemasukan.';
  String get totalDeductionPerIncome =>
      isEn ? 'Total Deduction / Income' : 'Total Potongan / Pemasukan';
  String targetLabel(String formattedTarget) => 'Target $formattedTarget';
  String get targetFullNextZero => isEn
      ? 'Target full — next deduction Rp 0'
      : 'Target sudah penuh — potongan berikutnya Rp 0';
  String remainingTargetNextCut(String formattedCut) => isEn
      ? 'Remaining target: next deduction $formattedCut'
      : 'Sisa target: potongan berikutnya $formattedCut';
  String get perIncomeSuffix => isEn ? 'per income' : 'per pemasukan';

  // ===========================================================================
  // ANALYTICS DASHBOARD & CSV EXPORT
  // ===========================================================================
  String get analyticsScreenTitle => isEn ? 'Analytics' : 'Analitik';
  String get exportCsvTooltip => isEn ? 'Export CSV' : 'Ekspor CSV';
  String get currentNetWorthLabel =>
      isEn ? 'Current Net Worth' : 'Kekayaan Bersih Saat Ini';
  String liquidAssetsLabel(String formatted) =>
      isEn ? 'Liquid Assets: $formatted' : 'Aset Likuid: $formatted';
  String payLaterDebtLabel(String formatted) =>
      isEn ? 'PayLater Debt: $formatted' : 'Utang PayLater: $formatted';
  String periodIncomeLabel(int months) =>
      isEn ? 'Income ($months Mo)' : 'Pemasukan ($months Bln)';
  String periodExpenseLabel(int months) =>
      isEn ? 'Expense ($months Mo)' : 'Pengeluaran ($months Bln)';
  String periodIncomeForLabel(String periodLabel) =>
      isEn ? 'Income ($periodLabel)' : 'Pemasukan ($periodLabel)';
  String periodExpenseForLabel(String periodLabel) =>
      isEn ? 'Expense ($periodLabel)' : 'Pengeluaran ($periodLabel)';
  String get periodSurplusLabel =>
      isEn ? 'Period Surplus' : 'Surplus Periode Ini';
  String get periodDeficitLabel =>
      isEn ? 'Period Deficit' : 'Defisit Periode Ini';
  String get analyticsPeriodSectionLabel =>
      isEn ? 'Historical Period' : 'Periode Analitik';
  String get analyticsPeriodCurrentCycle =>
      isEn ? 'This Cycle' : 'Siklus Ini';
  String get analyticsPeriodOneMonth => isEn ? '1 Mo' : '1 Bln';
  String get analyticsPeriodCustom => isEn ? 'Custom' : 'Kustom';
  String get analyticsGranularityDaily => isEn ? 'Daily' : 'Harian';
  String get analyticsGranularityWeekly => isEn ? 'Weekly' : 'Mingguan';
  String get analyticsGranularityMonthly => isEn ? 'Monthly' : 'Bulanan';
  String get monthlyCashflowChartTitle =>
      isEn ? 'Cashflow Chart' : 'Diagram Arus Kas';
  String get monthlyCashflowChartSubtitle => isEn
      ? 'Green surplus vs red deficit (excludes internal transfers)'
      : 'Surplus hijau vs defisit merah (tanpa transfer internal)';
  String get cashflowEmptyTitle =>
      isEn ? 'No Cashflow Data Yet' : 'Belum Ada Data Arus Kas';
  String get cashflowEmptySubtitle => isEn
      ? 'Record income or expenses in this period to view surplus/deficit bars.'
      : 'Catat pemasukan atau pengeluaran pada periode ini untuk melihat diagram arus kas.';

  String get growthProjectionTitle =>
      isEn ? 'Growth Projection' : 'Proyeksi Pertumbuhan';
  String get growthProjectionSubtitle => isEn
      ? 'If this net cashflow pattern continues forward'
      : 'Jika pola arus kas bersih ini berlanjut ke depan';
  String estimateAheadLabel(String horizon) =>
      isEn ? 'Estimate $horizon Ahead' : 'Estimasi $horizon ke Depan';
  String averageNetCashflowLabel(String formatted) => isEn
      ? 'Avg net cashflow: $formatted / mo'
      : 'Rata-rata arus kas bersih: $formatted / bln';
  String breakEvenBadge(int months) =>
      isEn ? 'Break-even ~$months mo' : 'Titik Impas ~$months bln';
  String get zeroBaseBadge =>
      isEn ? 'Initial Base Rp 0' : 'Basis Awal Rp 0';
  String get needSurplusBadge =>
      isEn ? 'Needs Cashflow Surplus' : 'Perlu Surplus Arus Kas';
  String get earlyEstimateNoHistory => isEn
      ? 'Early estimate: no transaction history yet. Projections adjust automatically once transactions are recorded.'
      : 'Estimasi awal: belum ada histori transaksi. Proyeksi akan menyesuaikan otomatis saat transaksi tercatat.';
  String earlyEstimateShortHistory(int days) => isEn
      ? 'Early estimate ($days active days < 30 days): monthly average is safely normalized to avoid first-week bias.'
      : 'Estimasi awal ($days hari data aktif < 30 hari): rata-rata bulanan dinormalisasi aman agar tidak bias di minggu pertama.';
  String get chartPastLabel => isEn ? 'Past' : 'Lalu';
  String get chartNowLabel => isEn ? 'Now' : 'Kini';
  String get chartHalfMonthOffsetLabel => isEn ? '+2W' : '+2 Mgg';
  String chartHorizonOffsetLabel(int months) =>
      isEn ? '+${months}M' : '+${months}B';
  String analyticsLoadError(String err) => isEn
      ? 'Failed to load analytics: $err'
      : 'Gagal memuat analitik: $err';

  String categoryBreakdownTitle(int months) => isEn
      ? 'Expense Breakdown by Category ($months Mo)'
      : 'Rincian Pengeluaran per Kategori ($months Bln)';
  String categoryBreakdownTitleForPeriod(String periodLabel) => isEn
      ? 'Expense Breakdown by Category ($periodLabel)'
      : 'Rincian Pengeluaran per Kategori ($periodLabel)';
  String get categoryBreakdownSubtitle => isEn
      ? 'Sorted by largest expense share'
      : 'Diurutkan dari porsi pengeluaran terbesar';
  String get noExpenseTitle =>
      isEn ? 'No Expenses Yet' : 'Belum Ada Pengeluaran';
  String get noExpenseSubtitle => isEn
      ? 'Category expense distribution will appear after recording outgoing transactions.'
      : 'Sebaran pengeluaran per kategori akan muncul setelah ada transaksi keluar.';

  String get customHorizonSheetTitle =>
      isEn ? 'Custom Projection Horizon' : 'Horizon Proyeksi Kustom';
  String get customHorizonSheetSubtitle => isEn
      ? 'Choose any horizon from 1 to 60 months (up to 5 years).'
      : 'Pilih rentang estimasi bebas antara 1 hingga 60 bulan (maks. 5 tahun).';
  String get customHorizonMonthsInputLabel =>
      isEn ? 'Duration (months)' : 'Durasi (bulan)';
  String get customHorizonRangeError =>
      isEn ? 'Enter a whole number between 1 and 60' : 'Masukkan angka bulat 1 sampai 60';
  String get customHorizonApplyButton => isEn ? 'Apply Horizon' : 'Terapkan Horizon';
  String customHorizonDurationSummary(int months) {
    final years = months ~/ 12;
    final remMonths = months % 12;
    if (isEn) {
      if (years == 0) return '$months ${months == 1 ? 'month' : 'months'}';
      if (remMonths == 0) {
        return '$months months ($years ${years == 1 ? 'year' : 'years'})';
      }
      return '$months months ($years yr $remMonths mo)';
    }
    if (years == 0) return '$months bulan';
    if (remMonths == 0) return '$months bulan ($years tahun)';
    return '$months bulan ($years thn $remMonths bln)';
  }

  String horizonShortLabel(int months) {
    if (isEn) {
      switch (months) {
        case 1:
          return '1 Mo';
        case 3:
          return '3 Mo';
        case 6:
          return '6 Mo';
        case 12:
          return '1 Yr';
        case 24:
          return '2 Yrs';
        case 36:
          return '3 Yrs';
        case 48:
          return '4 Yrs';
        case 60:
          return '5 Yrs';
        default:
          return '$months Mo';
      }
    }
    switch (months) {
      case 1:
        return '1 Bln';
      case 3:
        return '3 Bln';
      case 6:
        return '6 Bln';
      case 12:
        return '1 Thn';
      case 24:
        return '2 Thn';
      case 36:
        return '3 Thn';
      case 48:
        return '4 Thn';
      case 60:
        return '5 Thn';
      default:
        return '$months Bln';
    }
  }

  String get csvExportTitle =>
      isEn ? 'AI-Ready CSV Export' : 'Ekspor CSV Ramah AI';
  String get csvExportSubtitle => isEn
      ? 'Ready to analyze in ChatGPT, Claude, Gemini, or Excel'
      : 'Siap dianalisis di ChatGPT, Claude, Gemini, atau Excel';
  String get selectTimeRangeLabel =>
      isEn ? 'Select Time Range' : 'Pilih Rentang Waktu';
  String csvReadyCount(int count) => isEn
      ? '$count transactions ready to export'
      : '$count transaksi siap diekspor';
  String get csvEmptyRangeText => isEn
      ? 'No transactions in this time range'
      : 'Belum ada transaksi pada rentang waktu ini';
  String csvFileNameLabel(String fileName) =>
      isEn ? 'File name: $fileName' : 'Nama file: $fileName';
  String get saveOrShareCsvButton =>
      isEn ? 'Save / Share .CSV File' : 'Simpan / Bagikan File .CSV';
  String get copyCsvTextButton =>
      isEn ? 'Copy CSV Text' : 'Salin Teks CSV';

  // ===========================================================================
  // RECEIPT SCANNER SCREEN
  // ===========================================================================
  String get scannerScreenTitle =>
      isEn ? 'Scan Receipt' : 'Pindai Struk';
  String get privacyBannerTitle =>
      isEn ? '100% On-Device & Privacy Protected' : '100% On-Device & Privasi Terjaga';
  String get privacyBannerSubtitle => isEn
      ? 'Extracting amounts and merchants from cash receipts or transfer screenshots runs strictly in device memory without leaving your phone.'
      : 'Ekstraksi nominal dan nama toko dari foto struk tunai maupun screenshot bukti transfer diproses langsung di memori perangkat tanpa dikirim ke server.';
  String get chooseReceiptSourceTitle =>
      isEn ? 'Choose Receipt Image Source' : 'Pilih Sumber Gambar Struk';
  String get chooseReceiptSourceSubtitle => isEn
      ? 'Use the camera to snap a cash receipt or pick a transfer screenshot from your gallery.'
      : 'Gunakan kamera untuk memotret struk belanja tunai atau pilih screenshot bukti transfer dari galeri.';
  String get cameraButtonLabel =>
      isEn ? 'Snap Receipt (Camera)' : 'Foto Struk (Kamera)';
  String get galleryButtonLabel =>
      isEn ? 'Pick from Gallery' : 'Pilih dari Galeri';
  String get extractingOnDeviceText => isEn
      ? 'Extracting receipt text on device...'
      : 'Sedang mengekstrak teks struk di perangkat...';
  String get desktopPreviewBannerText => isEn
      ? 'Desktop Preview Mode: Camera & Google ML Kit run natively on Android. Use the OCR text simulator below to test receipt extraction & transaction prefill.'
      : 'Mode Preview Desktop: Kamera & Google ML Kit berjalan native di Android. Gunakan simulator teks OCR di bawah ini untuk menguji ekstraksi struk & prefill transaksi.';
  String get quickSamplesTitle =>
      isEn ? 'Quick Receipt & Transfer Samples' : 'Contoh Cepat Struk & Bukti Transfer';
  String get sampleMinimarketLabel =>
      isEn ? 'Minimarket Receipt (Cash)' : 'Struk Minimarket (Tunai)';
  String get sampleTransferJagoLabel =>
      isEn ? 'Bank Jago Transfer Proof' : 'Bukti Transfer Bank Jago';
  String get sampleGopayLabel =>
      isEn ? 'Culinary / GoPay Receipt' : 'Struk Kuliner / GoPay';
  String get rawOcrInputLabel =>
      isEn ? 'Simulate / Paste OCR Receipt Text' : 'Simulasi / Tempel Teks Struk OCR';
  String get rawOcrInputHint => isEn
      ? 'Paste sample receipt or transfer proof text here...'
      : 'Tempel contoh teks struk kasir atau bukti transfer di sini...';
  String get extractReceiptButton =>
      isEn ? 'Extract Receipt Text' : 'Ekstrak Teks Struk';
  String get extractedResultTitle =>
      isEn ? 'Receipt Extraction Result' : 'Hasil Ekstraksi Struk';
  String get detectedAmountLabel =>
      isEn ? 'Detected Amount' : 'Nominal Terdeteksi';
  String get amountUnreadableWarning => isEn
      ? 'Amount not detected — cursor will focus automatically on the amount field.'
      : 'Nominal belum terbaca — kursor akan otomatis diarahkan ke kolom nominal.';
  String get merchantOrPurposeLabel =>
      isEn ? 'Merchant / Purpose' : 'Merchant / Tujuan';
  String get notDetectedText => isEn ? 'Not detected' : 'Belum terdeteksi';
  String get paymentAccountHintLabel =>
      isEn ? 'Payment Account Hint' : 'Petunjuk Akun Pembayaran';
  String get defaultAutoAccountLabel =>
      isEn ? 'Default Account (Auto)' : 'Akun Default (Otomatis)';
  String get proceedToQuickAddButton =>
      isEn ? 'Proceed to Record Transaction' : 'Lanjut Catat Transaksi';
  String get ocrOtherAmountsLabel =>
      isEn ? 'Other detected amounts (tap to use):' : 'Nominal lain terdeteksi (ketuk untuk pilih):';
  String get ocrTransactionTypeLabel =>
      isEn ? 'Transaction Type' : 'Jenis Transaksi';
  String get ocrPaymentAccountLabel =>
      isEn ? 'Payment Account' : 'Akun Pembayaran';
  String ocrDetectedPaymentBadge(String source) =>
      isEn ? 'Detected: $source' : 'Terdeteksi: $source';
  String get ocrEditAmountHint => isEn ? '0' : '0';
  String get ocrEditMerchantHint =>
      isEn ? 'Store name or recipient' : 'Nama toko atau penerima';
  String get sampleAlfamartLabel => isEn ? 'Alfamart Thermal' : 'Struk Alfamart';
  String get sampleMechinLabel =>
      isEn ? 'Petshop Discount' : 'Struk Petshop (Diskon)';
  String get sampleShopeePayLabel =>
      isEn ? 'ShopeePay Transfer' : 'Transfer ShopeePay';

  // ===========================================================================
  // MULTI-PERSON RECEIVABLE & SMART SPLIT BILL (TIKET 3.7)
  // ===========================================================================
  String get splitBillActionTitle =>
      isEn ? 'Group Split / Split Bill' : 'Patungan / Split Bill';
  String get splitBillActionSubtitle => isEn
      ? 'Split equally or scan a ShopeeFood/GoFood receipt and track who has paid.'
      : 'Bagi rata atau scan struk ShopeeFood/GoFood & pantau siapa yang sudah bayar.';
  String get splitBillScreenTitle => isEn ? 'Split Bill' : 'Patungan';
  String get splitModeEqualTab => isEn ? 'Split Equally' : 'Bagi Rata';
  String get splitModeReceiptTab =>
      isEn ? 'From Receipt' : 'Dari Struk / Pesanan';
  String get splitActivityTitleLabel =>
      isEn ? 'Activity / Order Name' : 'Nama Kegiatan / Pesanan';
  String get splitActivityTitleHint =>
      isEn ? 'e.g., Futsal Court, ShopeeFood Lunch' : 'Misal: Lapangan Futsal, ShopeeFood Siang';
  String get splitTotalAmountLabel =>
      isEn ? 'Total Amount Paid' : 'Total Bayar';
  String get splitIncludeMeTitle =>
      isEn ? 'I am joining this split' : 'Aku ikut patungan';
  String get splitIncludeMeSubtitle => isEn
      ? 'Your own share counts as personal spending, not friend receivables.'
      : 'Bagianmu dicatat sebagai pengeluaran pribadi, tidak masuk piutang teman.';
  String get splitMeDefaultName => isEn ? 'Me' : 'Aku';
  String splitFriendDefaultName(int index) =>
      isEn ? 'Friend $index' : 'Teman $index';
  String get splitPeopleCountLabel =>
      isEn ? 'Number of People' : 'Jumlah Orang';
  String get splitParticipantsSectionTitle =>
      isEn ? 'Participants' : 'Daftar Peserta';
  String get splitAddParticipantHint =>
      isEn ? 'Add friend name...' : 'Tambah nama teman...';
  String get splitAddButton => isEn ? 'Add' : 'Tambah';
  String splitPerPersonSummary(String formattedAmount) => isEn
      ? '$formattedAmount / person'
      : '$formattedAmount / orang';
  String splitPerPersonRangeSummary(String minFormatted, String maxFormatted) =>
      isEn
          ? '$minFormatted – $maxFormatted / person'
          : '$minFormatted – $maxFormatted / orang';
  String get splitPreviewTitle =>
      isEn ? 'Live Split Preview' : 'Pratinjau Patungan';
  String get splitMyShareLabel =>
      isEn ? 'Your Share (Personal)' : 'Bagianmu (Pengeluaran)';
  String splitFriendsReceivableLabel(int friendsCount) => isEn
      ? 'Friend Receivables ($friendsCount ${friendsCount == 1 ? 'person' : 'people'})'
      : 'Total Piutang Teman ($friendsCount orang)';
  String get splitGrandTotalLabel =>
      isEn ? 'Grand Total' : 'Total Akhir';
  String get splitItemsSubtotalLabel =>
      isEn ? 'Items Subtotal' : 'Subtotal Pesanan';

  // Tab 2 — From Receipt / Order
  String get splitScanReceiptCardTitle =>
      isEn ? 'Scan / Load Order Receipt' : 'Scan / Pilih Struk Pesanan';
  String get splitScanReceiptCardSubtitle => isEn
      ? 'Auto-extract items, delivery/service fees, and ShopeeFood/GoFood vouchers on device.'
      : 'Ekstrak otomatis item, ongkir/biaya layanan, dan voucher ShopeeFood/GoFood di perangkat.';
  String get splitSimulateShopeeFoodButton =>
      isEn ? 'Simulate ShopeeFood Receipt' : 'Simulasi Struk ShopeeFood';
  String get splitPasteReceiptToggle =>
      isEn ? 'Paste Raw Receipt Text' : 'Tempel Teks Struk';
  String get splitApplyReceiptTextButton =>
      isEn ? 'Extract Order Items' : 'Ekstrak Daftar Pesanan';
  String get splitItemsSectionTitle =>
      isEn ? 'Order Items' : 'Daftar Item Pesanan';
  String get splitAddItemButton =>
      isEn ? 'Add Item' : 'Tambah Item';
  String get splitEmptyItemsHint => isEn
      ? 'Scan a receipt, tap Simulate ShopeeFood, or add order items manually.'
      : 'Scan struk, tekan Simulasi Struk ShopeeFood, atau tambah item secara manual.';
  String get splitTapParticipantsHint => isEn
      ? 'Tap names to assign this item (supports sharing):'
      : 'Ketuk nama peserta untuk menempelkan item (bisa share):';
  String get splitItemNameLabel =>
      isEn ? 'Item Name' : 'Nama Item';
  String get splitItemPriceLabel =>
      isEn ? 'Line Total Price' : 'Harga Total Baris';
  String get splitItemQtyLabel => isEn ? 'Qty' : 'Jml';
  String get splitFeesAndDiscountTitle =>
      isEn ? 'Fees & Discounts / Vouchers' : 'Biaya Tambahan & Diskon / Voucher';
  String get splitDeliveryFeeLabel =>
      isEn ? 'Delivery Fee' : 'Ongkir / Pengiriman';
  String get splitServiceFeeLabel =>
      isEn ? 'Service / App Fee' : 'Biaya Layanan';
  String get splitPackagingFeeLabel =>
      isEn ? 'Packaging Fee' : 'Biaya Kemasan';
  String get splitTaxLabel => isEn ? 'Tax / PB1' : 'Pajak / PB1';
  String get splitDiscountLabel =>
      isEn ? 'Total Discount / Voucher' : 'Total Diskon / Voucher';
  String get splitAdjustmentRuleTitle =>
      isEn ? 'Fee & Discount Split Rule' : 'Aturan Pembagian Ongkir & Diskon';
  String get splitRuleProportionalAll =>
      isEn ? 'Full Proportional (Recommended)' : 'Proporsional Penuh (Adil Voucher)';
  String get splitRuleEqualFees =>
      isEn ? 'Equal Fees, Proportional Discount' : 'Ongkir Rata, Diskon Proporsional';
  String splitUnassignedItemsWarning(int count) => isEn
      ? '$count item(s) have no participant assigned yet.'
      : '$count item belum dipilih pesertanya.';

  // Payment & Save
  String get splitRecordExpenseTitle =>
      isEn ? 'Record expense from account now' : 'Catat pengeluaran sekarang dari rekening';
  String get splitRecordExpenseSubtitle => isEn
      ? 'Deducts full bill from your selected liquid account and tracks friends\' shares as receivables.'
      : 'Memotong total bayar dari rekening terpilih dan mencatat bagian teman sebagai piutang.';
  String get splitPaymentAccountLabel =>
      isEn ? 'Paid From (Liquid Account)' : 'Dibayar Dari (Rekening Liquid)';
  String get splitExpenseCategoryLabel =>
      isEn ? 'Expense Category' : 'Kategori Pengeluaran';
  String get saveSplitBillButton =>
      isEn ? 'Save Split Bill' : 'Simpan Patungan';
  String get splitTitleRequiredError =>
      isEn ? 'Activity or order name is required.' : 'Nama kegiatan atau pesanan wajib diisi.';
  String get splitAmountRequiredError =>
      isEn ? 'Total bill must be greater than Rp 0.' : 'Total tagihan harus lebih besar dari Rp 0.';
  String get splitFriendRequiredError => isEn
      ? 'Add at least 1 friend to track receivables.'
      : 'Tambahkan minimal 1 teman untuk mencatat piutang.';
  String get splitUnassignedSubmitError => isEn
      ? 'Assign at least 1 participant to every item before saving.'
      : 'Tempelkan minimal 1 peserta pada setiap item sebelum menyimpan.';
  String splitSavedSnackbar(String title) => isEn
      ? 'Split bill "$title" saved!'
      : 'Patungan "$title" berhasil disimpan!';
  String splitReceiptExtractedSnackbar(int itemCount) => isEn
      ? 'Extracted $itemCount order items from receipt!'
      : 'Berhasil mengekstrak $itemCount item pesanan dari struk!';

  // Receivable Detail Sheet & Settlement
  String get receivableDetailTitle =>
      isEn ? 'Receivable Details' : 'Rincian Piutang Patungan';
  String receivablePaidProgress(int settledCount, int totalFriends) => isEn
      ? '$settledCount/$totalFriends paid'
      : '$settledCount/$totalFriends lunas';
  String get receivableAllSettledBadge =>
      isEn ? 'All Settled' : 'Semua Lunas';
  String get receivableStatusSettled => isEn ? 'Paid' : 'Lunas';
  String get receivableStatusPartial => isEn ? 'Partial' : 'Sebagian';
  String get receivableStatusUnpaid => isEn ? 'Unpaid' : 'Belum';
  String get receivableMyShareBadge =>
      isEn ? 'Your Share' : 'Bagianmu';
  String receivableRemainingLabel(String formatted) =>
      isEn ? 'Remaining: $formatted' : 'Sisa: $formatted';
  String receivablePaidLabel(String formatted) =>
      isEn ? 'Paid: $formatted' : 'Dibayar: $formatted';
  String get markAsPaidButton =>
      isEn ? 'Mark Paid' : 'Tandai Lunas';
  String get payPartialButton =>
      isEn ? 'Partial' : 'Sebagian';
  String get copyBillSummaryButton =>
      isEn ? 'Copy Bill Summary' : 'Salin Rincian Tagihan';
  String get editSplitBillButton =>
      isEn ? 'Edit Split' : 'Ubah Split';
  String get editOrDeletePocketButton =>
      isEn ? 'Edit / Delete Pocket' : 'Edit / Hapus Pocket';
  String get billSummaryCopiedSnackbar => isEn
      ? 'Bill summary copied — ready to paste in WhatsApp!'
      : 'Rincian tagihan disalin — siap tempel ke WhatsApp!';
  String settleConfirmTitle(String name) =>
      isEn ? 'Record Payment from $name' : 'Catat Pelunasan dari $name';
  String get settleDestinationAccountLabel =>
      isEn ? 'Receive Into (Liquid Account)' : 'Masuk ke Rekening (Liquid)';
  String get settleAmountLabel =>
      isEn ? 'Payment Amount' : 'Nominal Pelunasan';
  String get confirmSettlementButton =>
      isEn ? 'Confirm Payment' : 'Konfirmasi Pelunasan';
  String settlementSavedSnackbar(String name, String amount) => isEn
      ? 'Recorded $amount payment from $name!'
      : 'Pelunasan $amount dari $name berhasil dicatat!';
  String get settleAmountInvalidError => isEn
      ? 'Enter a valid amount greater than Rp 0.'
      : 'Masukkan nominal pelunasan yang valid (> Rp 0).';

  // WhatsApp Bill Share Template Labels
  String waBillHeader(String title) =>
      isEn ? 'Split Bill: $title' : 'Rincian Patungan: $title';
  String waBillTotalUnpaid(String formatted) =>
      isEn ? 'Total remaining: $formatted' : 'Total belum lunas: $formatted';
  String waBillFooter() =>
      isEn ? 'Recorded with Cerah' : 'Dicatat via Cerah';

  // ===========================================================================
  // NOTIFICATION LISTENER SETTINGS & SIMULATOR (TIKET 4.1)
  // ===========================================================================
  String get notificationSettingsTitle =>
      isEn ? 'Bank Notifications' : 'Notifikasi Bank';
  String get notificationSettingsEntrySubtitle => isEn
      ? '100% local in RAM, zero raw text or OTP stored'
      : '100% lokal di RAM, nol penyimpanan teks mentah & OTP';

  String get notificationPrivacyBannerTitle => isEn
      ? 'Privacy-First Guarantee (100% RAM)'
      : 'Jaminan Privasi Mutlak (100% RAM)';
  String get notificationPrivacyBannerBody => isEn
      ? 'Cerah only inspects notifications from your whitelisted finance apps in temporary RAM. OTPs, verification codes, and promos are blocked immediately and raw text is never saved or logged.'
      : 'Cerah hanya membaca notifikasi dari aplikasi keuangan di whitelist pada memori RAM sementara. Pesan OTP, kode verifikasi, dan promo langsung ditolak dan teks mentah tidak pernah disimpan ataupun dicatat di log.';

  String get desktopNotificationStatusTitle => isEn
      ? 'Android-Only Background Listener'
      : 'Layanan Latar Khusus Android';
  String get desktopNotificationStatusBody => isEn
      ? 'Automatic notification detection service is only active on Android devices.'
      : 'Layanan deteksi notifikasi otomatis hanya aktif di perangkat Android.';
  String get desktopNotificationStatusHint => isEn
      ? 'Use the simulator below on Linux Desktop to test how Cerah extracts bank notifications and blocks OTPs.'
      : 'Gunakan simulator di bawah ini pada Linux Desktop untuk menguji ekstraksi notifikasi bank dan pemblokiran OTP.';

  String get simulatorSectionTitle => isEn
      ? 'Bank Notification Simulator'
      : 'Simulasi Notifikasi Bank';
  String get simulatorSectionSubtitle => isEn
      ? 'Tap any sample notification to test local RAM parsing and Quick-Add prefill.'
      : 'Ketuk contoh notifikasi untuk menguji ekstraksi RAM lokal dan prefill Quick-Add.';
  String get simPresetJagoLabel =>
      isEn ? 'Bank Jago QRIS — Tahu Walik' : 'QRIS Bank Jago — Tahu Walik';
  String get simPresetJagoDesc => isEn
      ? 'Expense Rp15.000 • Maps to Bank Jago'
      : 'Pengeluaran Rp15.000 • Terpetakan ke Bank Jago';
  String get simPresetGopayLabel =>
      isEn ? 'GoPay — Kopi Susu' : 'GoPay — Kopi Susu';
  String get simPresetGopayDesc => isEn
      ? 'Expense Rp22.000 • Maps to GoPay'
      : 'Pengeluaran Rp22.000 • Terpetakan ke GoPay';
  String get simPresetSpaylaterLabel =>
      isEn ? 'SPayLater — Shopping' : 'SPayLater — Belanja';
  String get simPresetSpaylaterDesc => isEn
      ? 'Expense Rp120.000 • Maps to Shopee PayLater'
      : 'Pengeluaran Rp120.000 • Terpetakan ke Shopee PayLater';
  String get simPresetOtpBrimoLabel =>
      isEn ? 'BRImo OTP (Must Reject)' : 'OTP BRImo BRI (Ditolak Otomatis)';
  String get simPresetOtpBrimoDesc => isEn
      ? 'Verification code 482910 • Blocked by OTP Guard'
      : 'Kode verifikasi 482910 • Diblokir oleh OTP Guard';
  String get simBlockedBadge => isEn ? 'BLOCKED' : 'DIBLOKIR';
  String get simTestBadge => isEn ? 'SIMULATE' : 'SIMULASI';
  String get simOtpRejectedFeedback => isEn
      ? 'Blocked automatically: OTP / verification code notifications are never parsed or opened.'
      : 'Ditolak otomatis: Notifikasi OTP / kode verifikasi tidak pernah diproses atau dibuka.';
  String get simUnrecognizedFeedback => isEn
      ? 'Notification did not match a valid transaction.'
      : 'Notifikasi tidak cocok dengan pola transaksi yang valid.';

  String get androidPermissionsSectionTitle => isEn
      ? 'Android System Permissions'
      : 'Izin Sistem Android';
  String get notificationAccessTitle =>
      isEn ? 'Notification Access' : 'Akses Notifikasi';
  String get notificationAccessGrantedDesc => isEn
      ? 'Active — Cerah can detect whitelisted bank alerts.'
      : 'Aktif — Cerah dapat mendeteksi notifikasi aplikasi keuangan.';
  String get notificationAccessMissingDesc => isEn
      ? 'Required so Cerah can detect incoming bank notifications.'
      : 'Diperlukan agar Cerah dapat mendeteksi notifikasi transaksi masuk.';
  String get openNotificationAccessButton =>
      isEn ? 'Open Access Settings' : 'Buka Pengaturan Akses';

  String get postNotificationTitle =>
      isEn ? 'Local Action Notification (Android 13+)' : 'Notifikasi Lokal (Android 13+)';
  String get postNotificationGrantedDesc => isEn
      ? 'Allowed — Cerah can show tap-to-record alerts without overlay.'
      : 'Diizinkan — Cerah dapat menampilkan notifikasi ketuk-untuk-catat tanpa overlay.';
  String get postNotificationMissingDesc => isEn
      ? 'Allow local notifications so detected transactions appear cleanly.'
      : 'Izinkan notifikasi lokal agar transaksi terdeteksi bisa diketuk langsung.';
  String get grantPostNotificationButton =>
      isEn ? 'Allow Notifications' : 'Izinkan Notifikasi';

  String get batteryOptimizationTitle =>
      isEn ? 'Battery Optimization Exemption' : 'Pengecualian Penghemat Baterai';
  String get batteryOptimizationDesc => isEn
      ? 'Optional — Keeps the listener alive when the OS restricts background apps.'
      : 'Opsional — Membantu listener tetap aktif agar tidak dimatikan sistem.';
  String get openBatterySettingsButton =>
      isEn ? 'Battery Settings' : 'Pengaturan Baterai';

  String get autostartSettingsTitle =>
      isEn ? 'Autostart Settings' : 'Mulai Otomatis (Autostart)';
  String get autostartSettingsDesc => isEn
      ? 'Recommended on Xiaomi/HyperOS, Oppo, Vivo, & Samsung so the listener stays active in the background and after restart.'
      : 'Disarankan untuk Xiaomi/HyperOS, Oppo, Vivo, & Samsung agar listener tetap aktif di latar belakang dan setelah HP di-restart.';
  String get openAutostartSettingsButton =>
      isEn ? 'Autostart Settings' : 'Pengaturan Autostart';

  String get whitelistSectionTitle =>
      isEn ? 'Whitelisted Finance Apps' : 'Whitelist Aplikasi Keuangan';
  String get whitelistSectionSubtitle => isEn
      ? 'Notifications from apps outside this list are ignored immediately without reading their text.'
      : 'Notifikasi di luar daftar ini langsung diabaikan pada baris pertama tanpa membaca isinya.';
  String get statusActiveBadge => isEn ? 'ACTIVE' : 'AKTIF';
  String get statusInactiveBadge => isEn ? 'INACTIVE' : 'BELUM AKTIF';
  String get mappedDefaultAccountLabel =>
      isEn ? 'Default Account' : 'Akun Default';
  String mappedAccountLabel(String accountName) =>
      isEn ? 'Account: $accountName' : 'Akun: $accountName';
  String get whitelistSavedSnackbar => isEn
      ? 'Whitelist updated.'
      : 'Daftar whitelist diperbarui.';

  // ===========================================================================
  // MY QRIS (QRIS SAYA)
  // ===========================================================================
  String get myQrisTitle => isEn ? 'My QRIS' : 'QRIS Saya';
  String get myQrisTooltip => isEn ? 'Show My QRIS' : 'Tampilkan QRIS Saya';
  String get myQrisSettingsSubtitle => isEn
      ? 'Save, show, share, or replace your QRIS image offline'
      : 'Simpan, tampilkan, bagikan, atau ganti gambar QRIS secara offline';
  String get showMyQrisButton => isEn ? 'Show My QRIS' : 'Tampilkan QRIS Saya';
  String get shareQrisButton => isEn ? 'Share QRIS' : 'Bagikan QRIS';
  String get downloadQrisButton => isEn ? 'Download' : 'Simpan';
  String get changeQrisButton => isEn ? 'Change QRIS' : 'Ganti QRIS';
  String get uploadQrisButton =>
      isEn ? 'Choose QRIS Image' : 'Pilih Gambar QRIS';
  String get deleteQrisButton => isEn ? 'Remove QRIS' : 'Hapus QRIS';
  String get deleteQrisDialogTitle =>
      isEn ? 'Remove QRIS Image?' : 'Hapus Gambar QRIS?';
  String get deleteQrisDialogBody => isEn
      ? 'Your local QRIS image will be removed from Cerah. You can choose another image anytime.'
      : 'Gambar QRIS lokal akan dihapus dari Cerah. Anda dapat memilih gambar lain kapan saja.';
  String get qrisEmptyTitle =>
      isEn ? 'No QRIS Image Yet' : 'Belum Ada Gambar QRIS';
  String get qrisEmptySubtitle => isEn
      ? 'Choose your personal QRIS image from your gallery. Stored 100% locally on this device.'
      : 'Pilih gambar QRIS pribadi Anda dari galeri. Disimpan 100% lokal di perangkat ini.';
  String get qrisScanHelperText => isEn
      ? 'Ask your friend to scan this QRIS directly or tap Share to send via WhatsApp.'
      : 'Minta teman memindai QRIS ini langsung atau ketuk Bagikan untuk kirim ke WhatsApp.';
  String qrisBillHeader(String title, String? formattedAmount) {
    final prefix = isEn ? 'Bill' : 'Tagihan';
    if (formattedAmount != null && formattedAmount.isNotEmpty) {
      return '$prefix: $title • $formattedAmount';
    }
    return '$prefix: $title';
  }

  String qrisDownloadedSnackbar(String destination) => isEn
      ? 'QRIS saved to $destination'
      : 'QRIS berhasil disimpan ke $destination';
  String get qrisSavedSnackbar =>
      isEn ? 'QRIS image saved locally!' : 'Gambar QRIS berhasil disimpan!';
  String get qrisUpdatedSnackbar =>
      isEn ? 'QRIS image updated!' : 'Gambar QRIS berhasil diganti!';
  String get qrisDeletedSnackbar => isEn
      ? 'Local QRIS image removed.'
      : 'Gambar QRIS lokal telah dihapus.';
  String qrisActionFailedSnackbar(Object error) =>
      isEn ? 'Action failed: $error' : 'Gagal memproses QRIS: $error';
  String get qrisLocalBadge => isEn ? 'Saved Locally' : 'Tersimpan Lokal';

  // ===========================================================================
  // CUSTOM CATEGORY CREATION (BAGIAN 3)
  // ===========================================================================
  String get addCategoryChipLabel => isEn ? '+ Add' : '+ Tambah';
  String get addCategoryDialogTitle =>
      isEn ? 'Add New Category' : 'Tambah Kategori Baru';
  String get categoryNameLabel => isEn ? 'Category Name' : 'Nama Kategori';
  String get categoryNameHint =>
      isEn ? 'e.g. Badminton, Coffee' : 'Contoh: Badminton, Kopi';
  String get categoryNameRequiredError =>
      isEn ? 'Category name is required.' : 'Nama kategori wajib diisi.';
  String get saveCategoryButton =>
      isEn ? 'Save Category' : 'Simpan Kategori';
  String categoryCreatedSnackbar(String name) => isEn
      ? 'Category "$name" added'
      : 'Kategori "$name" berhasil ditambahkan';

  // ===========================================================================
  // EDITABLE ACTIVE CYCLE START (BAGIAN 4)
  // ===========================================================================
  String get activeCycleStartTitle =>
      isEn ? 'Active Cycle Start' : 'Mulai Siklus Aktif';
  String get activeCycleStartSubtitle => isEn
      ? 'Adjust start date if you forgot to recycle a few days ago'
      : 'Koreksi tanggal mulai bila lupa recycle beberapa hari lalu';
  String get cycleStartDateLabel => isEn ? 'Start Date' : 'Tanggal Mulai';
  String get cycleEndDateLabel => isEn ? 'End Date' : 'Tanggal Berakhir';
  String cycleLiveStatusPreview(int currentDay, int duration, int remaining) =>
      isEn
          ? 'Day $currentDay of $duration • $remaining days left'
          : 'Hari ke-$currentDay dari $duration • Sisa $remaining hari';
  String get presetTodayLabel => isEn ? 'Today' : 'Hari ini';
  String presetDaysAgoLabel(int days) => isEn
      ? '$days ${days == 1 ? 'day' : 'days'} ago'
      : '$days hari lalu';
  String get pickCycleStartDateButton =>
      isEn ? 'Pick Date' : 'Pilih Tanggal';

  // ===========================================================================
  // POCKET BILLING PERIOD & DONE VS RESET (BAGIAN 5)
  // ===========================================================================
  String get billingPeriodLabel =>
      isEn ? 'Billing Period' : 'Periode Tagihan';
  String get billingPeriodEveryPrefix => isEn ? 'Every' : 'Setiap';

  String periodUnitChipLabel(String unit) {
    switch (unit.toUpperCase()) {
      case 'DAY':
        return isEn ? 'Day' : 'Hari';
      case 'WEEK':
        return isEn ? 'Week' : 'Minggu';
      case 'MONTH':
        return isEn ? 'Month' : 'Bulan';
      case 'YEAR':
        return isEn ? 'Year' : 'Tahun';
      default:
        return isEn ? 'Month' : 'Bulan';
    }
  }

  String pocketCardPeriodBadge({
    required int value,
    required String unit,
    required bool isRecurring,
  }) {
    if (!isRecurring) {
      return isEn ? 'One-time' : 'Sekali pakai';
    }
    final safeVal = value < 1 ? 1 : value;
    switch (unit.toUpperCase()) {
      case 'DAY':
        if (safeVal == 1) return isEn ? 'Every 1 d' : 'Tiap 1 hr';
        return isEn ? 'Every $safeVal d' : 'Tiap $safeVal hr';
      case 'WEEK':
        return isEn ? 'Every $safeVal wk' : 'Tiap $safeVal mgg';
      case 'MONTH':
        return isEn ? 'Every $safeVal mo' : 'Tiap $safeVal bln';
      case 'YEAR':
        return isEn ? 'Every $safeVal yr' : 'Tiap $safeVal thn';
      default:
        return isEn ? 'Every $safeVal mo' : 'Tiap $safeVal bln';
    }
  }

  String pocketCycleDeductionPreview(int cycleDays, String formattedCut) => isEn
      ? 'Active $cycleDays-day cycle: deducts $formattedCut / cycle'
      : 'Siklus aktif $cycleDays hari: potong $formattedCut / siklus';

  String get billNatureLabel => isEn ? 'Bill Nature' : 'Sifat Tagihan';
  String get billNatureRecurringChip =>
      isEn ? 'Recurring' : 'Wajib Berulang';
  String get billNatureRecurringDesc => isEn
      ? 'Stays active continuously and automatically collects funds from zero after payment or period reset.'
      : 'Tetap aktif terus dan otomatis kembali mengumpulkan dana dari awal setelah tagihan dibayar atau di-reset.';
  String get billNatureOneTimeChip =>
      isEn ? 'One-Time' : 'Sekali Pakai';
  String get billNatureOneTimeDesc => isEn
      ? 'Can be marked as Done once the bill is settled.'
      : 'Bisa ditandai Selesai (Done) setelah tagihan tuntas.';

  String get markPocketDoneButton =>
      isEn ? 'Mark as Done' : 'Tandai Selesai (Done)';
  String get markPocketDoneDialogTitle =>
      isEn ? 'Mark Pocket as Done?' : 'Tandai Pocket Selesai (Done)?';
  String markPocketDoneDialogBody(
    String name,
    int allocatedAmount,
    String formattedAllocated,
  ) {
    if (allocatedAmount > 0) {
      return isEn
          ? 'Pocket "$name" will be marked as Done and archived. Remaining locked funds of $formattedAllocated will be released back to your Main Pocket (Safe-to-Spend). If you already paid this bill, record the expense first.'
          : 'Pocket "$name" akan ditandai Selesai (Done) dan diarsipkan. Sisa dana terkunci sebesar $formattedAllocated akan dilepas kembali ke Main Pocket (Uang Bebas Pakai). Jika tagihan sudah dibayar, catat pengeluarannya terlebih dulu.';
    }
    return isEn
        ? 'Pocket "$name" will be marked as Done and archived from active pockets.'
        : 'Pocket "$name" akan ditandai Selesai (Done) dan diarsipkan dari daftar pocket aktif.';
  }

  String pocketMarkedDoneSnackbar(String name) => isEn
      ? 'Pocket "$name" marked as Done'
      : 'Pocket "$name" ditandai Selesai (Done)';

  String get resetPocketPeriodButton =>
      isEn ? 'Reset Current Period' : 'Reset Periode Ini';
  String get resetPocketPeriodDialogTitle =>
      isEn ? 'Reset Current Period?' : 'Reset Periode Ini?';
  String resetPocketPeriodDialogBody(String name, String formattedAllocated) =>
      isEn
          ? 'Locked funds ($formattedAllocated) in "$name" will be reset to Rp 0 while keeping the pocket active so the next income cycle collects from the beginning.'
          : 'Dana terkunci ($formattedAllocated) pada "$name" akan dikembalikan ke Rp 0 sementara pocket tetap aktif agar pemasukan siklus berikutnya memotong ulang dari awal.';
  String pocketPeriodResetSnackbar(String name) => isEn
      ? 'Current period for "$name" reset to Rp 0'
      : 'Periode "$name" berhasil di-reset ke Rp 0';

  // ===========================================================================
  // XIAOMI DIAGNOSTICS & TEST NOTIFICATION (BAGIAN 1)
  // ===========================================================================
  String get listenerStatusTitle =>
      isEn ? 'Listener Service Status' : 'Status Koneksi Listener';
  String get listenerConnectedBadge =>
      isEn ? 'CONNECTED' : 'TERHUBUNG';
  String get listenerNeedsRebindBadge =>
      isEn ? 'NEEDS REBIND' : 'PERLU REBIND';
  String get listenerConnectedDesc => isEn
      ? 'Background service is bound in RAM and ready to detect whitelisted alerts.'
      : 'Service latar sudah terhubung di RAM dan siap mendeteksi notifikasi aplikasi keuangan.';
  String get listenerNeedsRebindDesc => isEn
      ? 'Listener is unbound. Tap Instant Rebind below to reconnect immediately without revoking permission or waiting 10 seconds.'
      : 'Listener sedang terputus. Tekan Sambungkan Ulang Instan di bawah untuk menyambung langsung tanpa mencabut izin atau menunggu 10 detik.';
  String get forceRebindButton =>
      isEn ? 'Instant Rebind' : 'Sambungkan Ulang Instan';
  String get rebindingButtonLabel =>
      isEn ? 'Reconnecting...' : 'Menyambungkan...';
  String get rebindSuccessSnackbar => isEn
      ? 'Listener reconnected instantly!'
      : 'Listener berhasil disambungkan ulang!';
  String get rebindPendingSnackbar => isEn
      ? 'Rebind requested. If it stays unbound on Xiaomi/HyperOS, enable Autostart below.'
      : 'Permintaan sambung ulang dikirim. Jika masih terputus di Xiaomi/HyperOS, aktifkan Mulai Otomatis (Autostart) di bawah.';
  String get sendTestNotificationButton =>
      isEn ? 'Send Test Notification' : 'Kirim Notifikasi Tes';
  String get testNotificationSentSnackbar => isEn
      ? 'Test notification sent! Tap it in the status bar to open Quick-Add.'
      : 'Notifikasi tes terkirim! Ketuk notifikasi di status bar untuk membuka Quick-Add.';
  String get testNotificationPermissionMissingSnackbar => isEn
      ? 'Please allow Local Notifications (Android 13+) first before sending a test notification.'
      : 'Izinkan Notifikasi Lokal (Android 13+) terlebih dahulu sebelum mengirim notifikasi tes.';
  String get simPresetJagoEnLabel => isEn
      ? 'Bank Jago (EN) — Aneka Gorengan'
      : 'Bank Jago (Inggris) — Aneka Gorengan';
  String get simPresetJagoEnDesc => isEn
      ? 'Expense Rp5.000 • English + Hyphen-Wrap Fix'
      : 'Pengeluaran Rp5.000 • Bahasa Inggris + Hyphen-Wrap Fix';

  // ===========================================================================
  // BACKUP & RESTORE LOKAL (TIKET 4.2)
  // ===========================================================================
  String get backupSettingsEntryTitle =>
      isEn ? 'Backup & Restore' : 'Cadangkan & Pulihkan Data';
  String get backupSettingsEntrySubtitle => isEn
      ? 'Export & import local JSON file to switch devices'
      : 'Ekspor & impor file JSON lokal untuk pindah perangkat';
  String get backupScreenAppBarTitle =>
      isEn ? 'Backup & Restore' : 'Cadangkan Data';

  String get backupPrivacyTitle =>
      isEn ? '100% Local & Offline' : '100% Lokal & Tanpa Cloud';
  String get backupPrivacyBody => isEn
      ? 'Your backup is created directly on this device as a local .json file without any cloud server. Keep the file private since it contains your personal financial records.'
      : 'File cadangan dibuat langsung di perangkat ini dalam format .json tanpa server cloud. Simpan file di tempat aman karena berisi catatan keuangan pribadimu.';

  String get backupCurrentDataTitle =>
      isEn ? 'Current Local Data' : 'Ringkasan Data Lokal';
  String get backupStatAccounts => isEn ? 'Accounts' : 'Akun';
  String get backupStatPockets => isEn ? 'Pockets' : 'Pocket';
  String get backupStatCategories => isEn ? 'Categories' : 'Kategori';
  String get backupStatTransactions => isEn ? 'Transactions' : 'Transaksi';
  String get backupStatParticipants =>
      isEn ? 'Split Friends' : 'Peserta Piutang';

  String get backupExportCardTitle =>
      isEn ? 'Export Local Backup' : 'Ekspor Cadangan Lokal';
  String get backupExportCardDesc => isEn
      ? 'Save all accounts, pockets, categories, transactions, split-bill friends, and cycle settings into one portable .json file.'
      : 'Simpan seluruh akun, pocket, kategori, transaksi, peserta piutang, dan pengaturan siklus ke dalam satu file .json.';
  String get backupExportButton =>
      isEn ? 'Export Backup (.json)' : 'Ekspor Backup (.json)';
  String get backupExportProcessing =>
      isEn ? 'Preparing backup...' : 'Menyiapkan backup...';

  String backupExportSharedSnackbar(String fileName) => isEn
      ? 'Backup ready to share: $fileName'
      : 'File backup siap dibagikan: $fileName';
  String backupExportSavedSnackbar(String filePath) => isEn
      ? 'Backup saved to: $filePath'
      : 'Backup tersimpan di: $filePath';
  String backupExportFailedSnackbar(Object err) => isEn
      ? 'Failed to export backup: $err'
      : 'Gagal mengekspor backup: $err';

  String get backupImportCardTitle =>
      isEn ? 'Import / Restore Backup' : 'Impor / Pulihkan Cadangan';
  String get backupImportCardDesc => isEn
      ? 'Restore your financial data from a Cerah .json backup file. The file is validated before replacing local data.'
      : 'Pulihkan data keuangan dari file backup .json Cerah. Isi file akan divalidasi penuh sebelum menimpa data lokal.';
  String get backupImportButton =>
      isEn ? 'Import / Restore (.json)' : 'Impor / Pulihkan (.json)';
  String get backupImportProcessing =>
      isEn ? 'Validating & restoring...' : 'Memvalidasi & memulihkan...';

  String get backupConfirmDialogTitle =>
      isEn ? 'Confirm Data Restore' : 'Konfirmasi Pulihkan Data';
  String get backupPreviewDateLabel =>
      isEn ? 'Backup Date' : 'Tanggal Backup';
  String get backupPreviewSchemaLabel =>
      isEn ? 'Schema Version' : 'Versi Skema';
  String get backupConfirmWarningTitle =>
      isEn ? 'Local Data Will Be Replaced' : 'Data Lokal Akan Diganti';
  String get backupConfirmWarningBody => isEn
      ? 'All current data on this device will be completely replaced with this backup file. This action cannot be undone.'
      : 'Seluruh data lokal saat ini di perangkat ini akan diganti sepenuhnya oleh isi file backup ini. Tindakan ini tidak dapat dibatalkan.';
  String get backupConfirmCancelButton => isEn ? 'Cancel' : 'Batal';
  String get backupConfirmRestoreButton =>
      isEn ? 'Restore Data' : 'Pulihkan Data';

  String backupRestoreSuccessSnackbar(int txCount, int pocketCount) => isEn
      ? 'Backup restored! $txCount transactions & $pocketCount pockets loaded.'
      : 'Data berhasil dipulihkan! $txCount transaksi & $pocketCount pocket dimuat.';
  String backupRestoreFailedSnackbar(Object err) => isEn
      ? 'Failed to restore backup: $err'
      : 'Gagal memulihkan backup: $err';

  String get backupFileTooLargeError => isEn
      ? 'Backup file is too large (max 20 MB).'
      : 'Ukuran file backup terlalu besar (maksimal 20 MB).';
  String get backupFileInvalidEncodingError => isEn
      ? 'File is not a valid UTF-8 JSON text file.'
      : 'File bukan teks JSON UTF-8 yang valid.';
  String get backupFileReadError => isEn
      ? 'Unable to read the selected file.'
      : 'Gagal membaca file yang dipilih.';

  String get backupValidationInvalidJson => isEn
      ? 'Invalid JSON format. Please choose a valid Cerah backup file.'
      : 'Format JSON tidak valid. Pilih file backup Cerah yang benar.';
  String get backupValidationInvalidApp => isEn
      ? 'This JSON file is not a Cerah backup.'
      : 'File JSON ini bukan file backup aplikasi Cerah.';
  String get backupValidationUnsupportedVersion => isEn
      ? 'Backup version is not supported by this version of Cerah.'
      : 'Versi format atau skema backup tidak didukung oleh versi Cerah ini.';
  String get backupValidationMissingTable => isEn
      ? 'Backup file is incomplete (required table data is missing).'
      : 'File backup tidak lengkap (struktur tabel wajib hilang).';
  String get backupValidationInvalidNumber => isEn
      ? 'Backup contains invalid nominal values (must be whole integers).'
      : 'Backup mengandung nilai nominal tidak valid (harus bilangan bulat).';
  String get backupValidationBrokenRelation => isEn
      ? 'Backup has broken internal references (account/pocket/category mismatch).'
      : 'Relasi internal backup rusak (referensi akun/pocket/kategori tidak cocok).';
  String get backupValidationInvalidData => isEn
      ? 'Backup contains invalid or corrupted fields. Local data was not changed.'
      : 'Backup mengandung kolom tidak valid atau korup. Data lokal tetap aman.';

  // ===========================================================================
  // ACCOUNTS MANAGEMENT & RECONCILIATION (TIKET 5.3)
  // ===========================================================================
  String get manageAccountsSettingsTitle =>
      isEn ? 'Manage Accounts' : 'Kelola Dompet & Rekening';
  String get manageAccountsSettingsSubtitle => isEn
      ? 'Edit wallets, PayLater accounts, default payment, & balance sync'
      : 'Atur saldo dompet, PayLater, akun utama, & penyesuaian saldo';
  String get accountsScreenTitle => isEn ? 'Accounts' : 'Dompet & Akun';
  String get totalLiquidAssetsLabel =>
      isEn ? 'Total Liquid Assets' : 'Total Aset Likuid';
  String get totalLiabilityDebtLabel =>
      isEn ? 'Total Running Debt' : 'Total Utang Berjalan';
  String get liquidAccountsSectionTitle =>
      isEn ? 'Wallets & Banks (Liquid)' : 'Dompet & Bank (Likuid)';
  String get liabilityAccountsSectionTitle =>
      isEn ? 'PayLater & Liabilities' : 'PayLater & Liabilitas';
  String get noLiquidAccountsLabel =>
      isEn ? 'No liquid accounts yet.' : 'Belum ada dompet likuid.';
  String get noLiabilityAccountsLabel => isEn
      ? 'No PayLater or liability accounts yet.'
      : 'Belum ada akun PayLater atau liabilitas.';
  String get defaultAccountBadge => isEn ? 'Default' : 'Utama';
  String get liabilityAccountBadge => isEn ? 'Liability' : 'Liabilitas';
  String get liquidAccountTypeLabel => isEn ? 'Wallet / Bank' : 'Dompet / Bank';
  String get liabilityAccountTypeLabel =>
      isEn ? 'PayLater / Debt' : 'PayLater / Utang';
  String get reconcileBalanceButton =>
      isEn ? 'Reconcile' : 'Sesuaikan Saldo';
  String get editAccountButton => isEn ? 'Edit' : 'Edit';
  String get setDefaultAccountButton =>
      isEn ? 'Set Default' : 'Jadikan Utama';
  String get addAccountButton => isEn ? 'Add Account' : 'Tambah Akun';
  String get addAccountSheetTitle =>
      isEn ? 'Add Account / Wallet' : 'Tambah Dompet / Akun';
  String get editAccountSheetTitle =>
      isEn ? 'Edit Account / Wallet' : 'Edit Dompet / Akun';
  String get accountNameLabel => isEn ? 'Account Name' : 'Nama Akun / Dompet';
  String get accountNameHint =>
      isEn ? 'e.g. BCA, OVO, GoPayLater' : 'Misal: BCA, OVO, GoPayLater';
  String get accountNameRequiredError => isEn
      ? 'Account name cannot be empty.'
      : 'Nama akun tidak boleh kosong.';
  String get accountTypeLabel => isEn ? 'Account Type' : 'Tipe Akun';
  String get accountTypeLockedHint => isEn
      ? 'Account type is locked after creation to protect transaction history.'
      : 'Tipe akun dikunci setelah dibuat agar riwayat transaksi tetap akurat.';
  String get initialBalanceLabel =>
      isEn ? 'Initial Balance (Optional)' : 'Saldo Awal (Opsional)';
  String get initialDebtLabel =>
      isEn ? 'Current Running Debt (Optional)' : 'Utang Berjalan Saat Ini (Opsional)';
  String get currentBalanceReadOnlyLabel =>
      isEn ? 'Current Balance' : 'Saldo Saat Ini';
  String get setAsDefaultPaymentTitle =>
      isEn ? 'Set as Default Payment Account' : 'Jadikan Akun Utama';
  String get setAsDefaultPaymentSubtitle => isEn
      ? 'Auto-selected when opening Quick-Add or Scan Receipt.'
      : 'Otomatis terpilih saat membuka Catat Cepat atau Scan Struk.';
  String get defaultAccountLockedHint => isEn
      ? 'This is currently your default wallet. Choose another wallet as default to change it.'
      : 'Akun ini sedang menjadi akun utama. Pilih dompet lain sebagai utama untuk menggantinya.';
  String get saveAccountButton => isEn ? 'Save Account' : 'Simpan Akun';
  String get deleteAccountButton => isEn ? 'Delete Account' : 'Hapus Akun';
  String get deleteAccountDialogTitle =>
      isEn ? 'Delete Account?' : 'Hapus Akun?';
  String deleteAccountDialogBody(String name) => isEn
      ? 'Account "$name" will be permanently removed. Only unused, non-default accounts can be deleted.'
      : 'Akun "$name" akan dihapus permanen. Hanya akun tanpa transaksi dan bukan akun utama yang dapat dihapus.';
  String accountCreatedSnackbar(String name) =>
      isEn ? 'Account "$name" added.' : 'Akun "$name" berhasil ditambahkan.';
  String accountUpdatedSnackbar(String name) =>
      isEn ? 'Account "$name" updated.' : 'Akun "$name" berhasil diperbarui.';
  String accountDeletedSnackbar(String name) =>
      isEn ? 'Account "$name" deleted.' : 'Akun "$name" berhasil dihapus.';
  String defaultAccountChangedSnackbar(String name) => isEn
      ? '"$name" is now your default payment account.'
      : '"$name" sekarang menjadi akun pembayaran utama.';
  String deleteAccountBlockedHasTransactions(int count) => isEn
      ? 'Cannot delete: this account is still referenced by $count transaction(s).'
      : 'Tidak dapat dihapus: akun ini masih dirujuk oleh $count transaksi.';
  String get deleteAccountBlockedOnlyLiquid => isEn
      ? 'Cannot delete your only liquid wallet account.'
      : 'Tidak dapat menghapus satu-satunya akun dompet likuid.';
  String get deleteAccountBlockedIsDefault => isEn
      ? 'Set another wallet as default first before deleting this account.'
      : 'Pindahkan akun utama ke dompet lain terlebih dahulu sebelum menghapus akun ini.';
  String failedToLoadAccounts(Object err) =>
      isEn ? 'Failed to load accounts: $err' : 'Gagal memuat akun: $err';

  // Reconcile Sheet
  String get reconcileSheetTitle =>
      isEn ? 'Reconcile Balance' : 'Sesuaikan Saldo';
  String get recordedBalanceLabel =>
      isEn ? 'Recorded Balance' : 'Saldo Tercatat';
  String get recordedDebtLabel =>
      isEn ? 'Recorded Debt' : 'Utang Tercatat';
  String get actualBalanceInputLabel =>
      isEn ? 'Actual Balance Now' : 'Saldo Aktual Saat Ini';
  String get actualDebtInputLabel =>
      isEn ? 'Actual Running Debt Now' : 'Utang Aktual Saat Ini';
  String get balanceDifferenceLabel => isEn ? 'Difference' : 'Selisih';
  String get balanceAlreadyMatchesLabel =>
      isEn ? 'Already matches' : 'Sudah sesuai';
  String projectedSafeToSpendAfterReconcile(String formattedAmount) => isEn
      ? 'Projected Safe-to-Spend: $formattedAmount'
      : 'Proyeksi Uang Bebas Pakai: $formattedAmount';
  String get reconcileModeLabel =>
      isEn ? 'Adjustment Method' : 'Metode Penyesuaian';
  String get reconcileDirectOptionTitle =>
      isEn ? 'Direct Correction' : 'Koreksi Langsung';
  String get reconcileDirectOptionSubtitle => isEn
      ? 'Updates balance directly without affecting expense charts.'
      : 'Perbarui saldo langsung tanpa mengotori grafik pengeluaran.';
  String get reconcileRecordTxOptionTitle =>
      isEn ? 'Record Adjustment Tx' : 'Catat Transaksi Penyesuaian';
  String get reconcileRecordTxOptionSubtitle => isEn
      ? 'Updates balance and logs a non-primary adjustment entry in history.'
      : 'Perbarui saldo sekaligus catat transaksi penyesuaian non-utama di riwayat.';
  String get reconcileNoteLabel =>
      isEn ? 'Note (Optional)' : 'Catatan (Opsional)';
  String get reconcileNoteHint => isEn
      ? 'e.g. Monthly bank admin fee or balance check'
      : 'Misal: Cek saldo ATM / biaya admin bank';
  String get confirmReconcileButton =>
      isEn ? 'Save Balance' : 'Simpan Saldo';
  String reconcileSuccessSnackbar(String name, String formattedActual) => isEn
      ? 'Balance of "$name" synced to $formattedActual.'
      : 'Saldo "$name" disesuaikan menjadi $formattedActual.';
  String get reconcileNoChangeSnackbar => isEn
      ? 'Balance already matches actual amount.'
      : 'Saldo sudah sesuai dengan nominal aktual.';

  // ===========================================================================
  // ARCHIVED POCKETS & RESTORE (TIKET 5.4)
  // ===========================================================================
  String archivedPocketsChipLabel(int count) =>
      isEn ? 'Archive ($count)' : 'Arsip ($count)';
  String get archivedPocketsSheetTitle =>
      isEn ? 'Archived Pockets' : 'Arsip Pocket';
  String get archivedPocketsEmptyTitle =>
      isEn ? 'No Archived Pockets' : 'Tidak Ada Pocket di Arsip';
  String get archivedPocketsEmptySubtitle => isEn
      ? 'Deactivated or completed pockets will appear here so you can restore them anytime.'
      : 'Pocket yang dinonaktifkan atau ditandai selesai akan tampil di sini agar bisa diaktifkan kembali kapan saja.';
  String get archivedPocketDoneStatus =>
      isEn ? 'Completed / Inactive' : 'Selesai / Nonaktif';
  String archivedPocketTargetLabel(String formattedTarget) =>
      isEn ? 'Last target: $formattedTarget' : 'Target terakhir: $formattedTarget';
  String archivedPocketLockedLabel(String formattedLocked) =>
      isEn ? 'Saved allocation: $formattedLocked' : 'Dana tersimpan: $formattedLocked';
  String get restorePocketButton =>
      isEn ? 'Restore' : 'Aktifkan Kembali';
  String get deletePermanentlyButton =>
      isEn ? 'Delete Permanently' : 'Hapus Permanen';
  String get restorePocketDialogTitle =>
      isEn ? 'Restore Pocket?' : 'Aktifkan Kembali Pocket?';
  String restorePocketDialogBody(
    String name,
    String formattedLocked,
    String formattedProjectedSafe,
    bool willDeficit,
  ) {
    if (isEn) {
      final base =
          'Restoring "$name" will lock $formattedLocked back from your Safe-to-Spend (projected: $formattedProjectedSafe).';
      return willDeficit
          ? '$base\n\nWarning: Your Safe-to-Spend will become negative (deficit)!'
          : base;
    }
    final base =
        'Mengaktifkan kembali "$name" akan mengunci $formattedLocked dari Uang Bebas Pakai (proyeksi: $formattedProjectedSafe).';
    return willDeficit
        ? '$base\n\nPeringatan: Uang Bebas Pakai akan menjadi minus (defisit)!'
        : base;
  }
  String pocketRestoredSnackbar(String name) => isEn
      ? 'Pocket "$name" restored to Home.'
      : 'Pocket "$name" berhasil diaktifkan kembali.';

  // ===========================================================================
  // TRANSACTION HISTORY, DETAIL, & ATOMIC EDIT/DELETE (TIKET 5.2)
  // ===========================================================================
  String get seeAllTransactionsButton => isEn ? 'See All' : 'Lihat Semua';
  String get transactionHistoryTitle => isEn ? 'History' : 'Riwayat';
  String get searchTransactionsHint => isEn
      ? 'Search note, category, account...'
      : 'Cari catatan, kategori, akun...';
  String get filterAllLabel => isEn ? 'All' : 'Semua';
  String get filterPeriodAll => isEn ? 'All Time' : 'Semua';
  String get filterPeriodCurrentCycle =>
      isEn ? 'This Cycle' : 'Siklus Ini';
  String get filterPeriodThisMonth => isEn ? 'This Month' : 'Bulan Ini';
  String get filterPeriodCustom => isEn ? 'Custom' : 'Kustom';
  String get filterAccountChipDefault => isEn ? 'Account' : 'Akun';
  String get filterCategoryChipDefault => isEn ? 'Category' : 'Kategori';
  String get filterAllAccountsOption =>
      isEn ? 'All Accounts' : 'Semua Akun';
  String get filterAllCategoriesOption =>
      isEn ? 'All Categories' : 'Semua Kategori';
  String get chooseAccountFilterTitle =>
      isEn ? 'Filter by Account' : 'Filter Akun';
  String get chooseCategoryFilterTitle =>
      isEn ? 'Filter by Category' : 'Filter Kategori';
  String get resetFiltersButton => isEn ? 'Reset' : 'Reset';
  String filteredCountLabel(int count) =>
      isEn ? '$count transactions' : '$count transaksi';
  String get filteredIncomeSummaryLabel => isEn ? 'Income' : 'Masuk';
  String get filteredExpenseSummaryLabel => isEn ? 'Expense' : 'Keluar';
  String get noFilteredTransactionsTitle => isEn
      ? 'No Matching Transactions'
      : 'Tidak Ada Transaksi yang Cocok';
  String get noFilteredTransactionsSubtitle => isEn
      ? 'Try changing your search keyword or clearing active filters.'
      : 'Coba ubah kata kunci pencarian atau hapus filter yang aktif.';
  String get transactionDetailTitle =>
      isEn ? 'Transaction Details' : 'Detail Transaksi';
  String get transactionDetailDateLabel =>
      isEn ? 'Date & Time' : 'Tanggal & Jam';
  String get transactionDetailAccountLabel => isEn ? 'Account' : 'Akun';
  String get transactionDetailTransferFlowLabel =>
      isEn ? 'Transfer Flow' : 'Alur Transfer';
  String get transactionDetailCategoryLabel => isEn ? 'Category' : 'Kategori';
  String get transactionDetailPocketLabel => isEn ? 'Pocket' : 'Pocket';
  String get transactionDetailNoteLabel =>
      isEn ? 'Merchant / Note' : 'Tujuan / Catatan';
  String get balanceAdjustmentBadge =>
      isEn ? 'Balance Adjustment' : 'Penyesuaian Saldo';
  String get legacyTransferUnknownDest => isEn
      ? 'Not recorded (legacy transfer)'
      : 'Tidak tercatat (transfer lawas)';
  String get legacyTransferRollbackNotice => isEn
      ? 'This legacy transfer has no recorded destination account. Editing or deleting it only adjusts the source account balance; adjust the destination balance manually in Accounts (Reconcile) if needed.'
      : 'Transfer lawas ini tidak mencatat akun tujuan. Mengubah atau menghapusnya hanya menyesuaikan saldo akun asal; sesuaikan saldo akun tujuan secara manual di menu Akun (Sesuaikan Saldo) bila perlu.';
  String get primaryIncomeDeleteNotice => isEn
      ? 'This is a Primary Income. Deleting it deducts the account balance, while the active cycle dates and previously auto-allocated pockets stay unchanged — adjust them manually if needed.'
      : 'Transaksi ini adalah Pemasukan Utama. Menghapusnya akan mengurangi saldo akun terkait, namun tanggal siklus aktif dan alokasi pocket otomatis tetap dipertahankan — sesuaikan manual bila perlu.';
  String get primaryIncomeEditNotice => isEn
      ? 'Editing an existing Primary Income updates the account balance and details without re-cutting pockets or re-resetting your active cycle.'
      : 'Mengedit Pemasukan Utama hanya memperbarui saldo akun & detail transaksi tanpa memotong ulang pocket kewajiban ataupun me-reset siklus aktif.';
  String get splitBillReceivableNotice => isEn
      ? 'This transaction is linked to a Split Bill receivable pocket. Editing or deleting it updates the account balance and total pocket receivable, while individual participant payment statuses remain unchanged.'
      : 'Transaksi ini terhubung ke pocket piutang Patungan (Split Bill). Mengubah atau menghapusnya akan memperbarui saldo akun & total piutang pocket, namun rincian status bayar per peserta tetap dipertahankan.';
  String get editTransactionButton => isEn ? 'Edit' : 'Edit';
  String get deleteTransactionButton => isEn ? 'Delete' : 'Hapus';
  String get editTransactionTitle =>
      isEn ? 'Edit Transaction' : 'Edit Transaksi';
  String get deleteTransactionDialogTitle =>
      isEn ? 'Delete Transaction?' : 'Hapus Transaksi?';
  String deleteTransactionDialogBody(String formattedAmount) => isEn
      ? 'Deleting this $formattedAmount transaction will automatically revert its effect on your account and pocket balances.'
      : 'Menghapus transaksi sebesar $formattedAmount ini akan otomatis mengembalikan dampaknya ke saldo akun dan pocket terkait.';
  String transactionUpdatedSnackbar(String formattedAmount) => isEn
      ? 'Transaction updated ($formattedAmount).'
      : 'Transaksi berhasil diperbarui ($formattedAmount).';
  String transactionDeletedSnackbar(String formattedAmount) => isEn
      ? 'Transaction deleted ($formattedAmount) & balances reverted.'
      : 'Transaksi dihapus ($formattedAmount) & saldo dikembalikan.';
  String transactionDeleteFailed(Object error) => isEn
      ? 'Failed to delete transaction: $error'
      : 'Gagal menghapus transaksi: $error';
  String get archivedPocketSuffix => isEn ? 'Archived' : 'Arsip';

  // ===========================================================================
  // POCKET PRIVACY & LIFECYCLE (TIKET 6.1)
  // ===========================================================================
  String get hideFromHomeTitle =>
      isEn ? 'Hide from Home' : 'Sembunyikan dari Beranda';
  String get hideFromHomeSubtitle => isEn
      ? 'Stays active, keeps locking funds from Safe-to-Spend, and still receives cycle auto-deductions.'
      : 'Tetap aktif, tetap mengunci kas di Uang Bebas Pakai, dan tetap menerima potongan siklus otomatis.';
  String hiddenPocketsChipLabel(int count) =>
      isEn ? 'Hidden ($count)' : 'Tersembunyi ($count)';
  String get hiddenPocketBadgeTooltip =>
      isEn ? 'Hidden from Home' : 'Tersembunyi dari Beranda';
  String allPocketsHiddenTitle(int count) => isEn
      ? 'All $count Active Pocket${count == 1 ? '' : 's'} Hidden'
      : 'Semua $count Pocket Aktif Disembunyikan';
  String get allPocketsHiddenSubtitle => isEn
      ? 'Locked funds are still active and deducted from Safe-to-Spend. Tap below to peek temporarily.'
      : 'Dana terkunci tetap aktif dan memotong Uang Bebas Pakai. Ketuk di bawah untuk melihat sementara.';
  String get peekHiddenPocketsButton =>
      isEn ? 'Peek Temporarily' : 'Tampilkan Sementara';

  String get closePocketButton =>
      isEn ? 'End / Close Pocket' : 'Selesai / Tutup Pocket';
  String get pausePocketButton =>
      isEn ? 'Pause Temporarily' : 'Nonaktifkan Sementara';
  String get closePocketDialogTitle =>
      isEn ? 'End / Close Pocket?' : 'Selesai / Tutup Pocket?';
  String closePocketZeroBody(String name) => isEn
      ? 'Pocket "$name" will be marked Completed / Settled and moved to Archived Pockets. Your transaction history remains intact.'
      : 'Pocket "$name" akan ditandai Selesai / Lunas dan dipindahkan ke Arsip Pocket. Riwayat transaksi tetap tersimpan aman.';
  String closePocketReceivableBody(
    String name,
    int remainingAmount,
    String formattedRemaining,
  ) {
    if (isEn) {
      if (remainingAmount > 0) {
        return 'Pocket "$name" will be closed and moved to Archive as Completed. The remaining receivable balance of $formattedRemaining will be cleared to Rp 0.';
      }
      return 'Pocket "$name" will be marked Completed / Settled and moved to Archived Pockets.';
    }
    if (remainingAmount > 0) {
      return 'Pocket "$name" akan ditutup dan diarsipkan sebagai Selesai / Lunas. Sisa catatan piutang sebesar $formattedRemaining akan dinolkan.';
    }
    return 'Pocket "$name" akan ditandai Selesai / Lunas dan dipindahkan ke Arsip Pocket.';
  }

  String closePocketSmartSubtitle(String name, String formattedLocked) => isEn
      ? '"$name" still has $formattedLocked locked. Choose how to handle this balance:'
      : '"$name" masih memiliki dana terkunci sebesar $formattedLocked. Pilih cara menangani sisa dana:';
  String get closeOptionReleaseTitle => isEn
      ? 'Release Funds to Safe-to-Spend & Close'
      : 'Cairkan Sisa ke Safe-to-Spend & Tutup';
  String closeOptionReleaseSubtitle(String formattedLocked) => isEn
      ? 'Returns $formattedLocked back to Safe-to-Spend without recording a new expense.'
      : 'Mengembalikan $formattedLocked ke Uang Bebas Pakai tanpa mencatat pengeluaran baru.';
  String get closeOptionExpenseTitle => isEn
      ? 'Record Closing Expense & Close'
      : 'Catat Pengeluaran Penutup + Tutup';
  String closeOptionExpenseSubtitle(String formattedLocked) => isEn
      ? 'Records a $formattedLocked expense from a liquid account so bank balance & history stay accurate.'
      : 'Mencatat pengeluaran $formattedLocked dari akun likuid agar saldo bank & riwayat tetap akurat.';
  String get closeExpenseAccountLabel =>
      isEn ? 'Deduct From Liquid Account' : 'Potong dari Akun Likuid';
  String get closeExpenseNoteLabel =>
      isEn ? 'Closing Note (Optional)' : 'Catatan Penutupan (Opsional)';
  String get confirmCloseReleaseButton =>
      isEn ? 'Release & Close' : 'Cairkan & Tutup';
  String get confirmCloseExpenseButton =>
      isEn ? 'Record & Close' : 'Catat & Tutup';
  String get confirmClosePocketButton =>
      isEn ? 'Close Pocket' : 'Tutup Pocket';

  String pocketClosedReleaseSnackbar(String name) => isEn
      ? 'Pocket "$name" completed & moved to Archive.'
      : 'Pocket "$name" selesai & dipindahkan ke Arsip.';
  String pocketClosedWithExpenseSnackbar(String name, String formattedAmount) =>
      isEn
          ? 'Pocket "$name" closed with $formattedAmount expense recorded.'
          : 'Pocket "$name" ditutup & pengeluaran $formattedAmount tercatat.';

  String get autoCloseDebtSettledTitle =>
      isEn ? 'Debt Fully Paid!' : 'Hutang Sudah Lunas!';
  String autoCloseDebtSettledBody(String name) => isEn
      ? 'Your debt in "$name" has reached Rp 0. Close this pocket and move it to Archive?'
      : 'Hutang pada "$name" sudah mencapai Rp 0. Tutup pocket ini dan pindahkan ke Arsip?';
  String get autoCloseReceivableSettledTitle =>
      isEn ? 'All Settled!' : 'Semua Sudah Lunas!';
  String autoCloseReceivableSettledBody(String name) => isEn
      ? 'Everyone in "$name" has settled their share. Close this pocket and move it to Archive?'
      : 'Seluruh peserta pada "$name" sudah lunas. Tutup pocket ini dan pindahkan ke Arsip?';
  String get autoCloseLaterButton => isEn ? 'Later' : 'Nanti Saja';

  String get archivedStatusCompletedBadge =>
      isEn ? 'Completed / Settled' : 'Selesai / Lunas';
  String get archivedStatusPausedBadge => isEn ? 'Paused' : 'Dijeda';
  String get archivedPocketZeroLockedLabel =>
      isEn ? 'Locked funds: Rp 0' : 'Dana terkunci: Rp 0';

  // ==========================================
  // IN-APP UPDATE CHECKER & CHANGELOG (Tiket 7.1)
  // ==========================================
  String get appUpdatesSettingsTitle =>
      isEn ? 'App Updates' : 'Pembaruan Aplikasi';
  String appUpdatesInstalledVersionSubtitle(String displayVersion) => isEn
      ? 'Installed version: $displayVersion • Check official GitHub Releases'
      : 'Versi terpasang: $displayVersion • Cek rilis resmi GitHub';
  String get checkForUpdatesButton =>
      isEn ? 'Check for Updates' : 'Cek Pembaruan';
  String get checkingForUpdatesButton =>
      isEn ? 'Checking...' : 'Memeriksa...';
  String get previewUpdateSheetButton =>
      isEn ? 'Preview Update Dialog' : 'Simulasi Pratinjau Update';
  String appAlreadyUpToDateSnackbar(String displayVersion) => isEn
      ? 'Cerah is already up to date ($displayVersion).'
      : 'Cerah sudah menggunakan versi terbaru ($displayVersion).';
  String get updateCheckOfflineSnackbar => isEn
      ? 'Unable to check for updates. Please check your internet connection.'
      : 'Tidak dapat memeriksa pembaruan. Cek koneksi internet Anda.';

  String get updateAvailableSheetTitle =>
      isEn ? 'Update Available' : 'Update Tersedia';
  String get updateWhatsNewHeader =>
      isEn ? "What's New" : 'Apa yang Baru';
  String get updateDefaultChangelogLine => isEn
      ? 'Bug fixes, performance improvements, and stability enhancements.'
      : 'Perbaikan bug, peningkatan performa, dan stabilitas aplikasi.';
  String get updateDownloadApkButton =>
      isEn ? 'Download Update (APK)' : 'Unduh Update (APK)';
  String get updateOpenReleasePageButton =>
      isEn ? 'Open Release Page' : 'Buka Halaman Rilis';
  String get updateLaterButton => isEn ? 'Later' : 'Nanti';
  String get updateSkipVersionButton =>
      isEn ? 'Skip This Version' : 'Lewati Versi Ini';
  String get updatePrivacyCaption => isEn
      ? 'Official read-only check from GitHub Releases • Zero user data sent'
      : 'Cek resmi read-only dari GitHub Releases • Nol data pribadi dikirim';
  String updateSkippedSnackbar(String tagName) => isEn
      ? 'Skipped $tagName. You can still update anytime from Settings.'
      : 'Versi $tagName dilewati. Anda tetap bisa update kapan saja dari Pengaturan.';
  String get updateOpenLinkFailedSnackbar => isEn
      ? 'Could not open the download link on this device.'
      : 'Gagal membuka tautan unduhan di perangkat ini.';

  // ==========================================
  // POCKET DETAIL, CONSUMABLE ITEMS, PAYLATER SYNC, INLINE SPLIT BILL,
  // & MERCHANT / NOTE / LOCATION (v6)
  // ==========================================
  String get pocketDetailSubtitle => isEn ? 'Pocket Details' : 'Detail Pocket';
  String get editPocketButton => isEn ? 'Edit Pocket' : 'Edit Pocket';
  String get recordForPocketButton =>
      isEn ? 'Record Transaction' : 'Catat Transaksi';
  String get reconcilePayLaterButton =>
      isEn ? 'Reconcile PayLater' : 'Sesuaikan PayLater';

  // Pocket Line Items & Lifespan
  String get pocketItemsSectionTitle =>
      isEn ? 'Item Breakdown & Lifespan' : 'Rincian Barang & Masa Pakai';
  String get addPocketItemButton => isEn ? 'Add Item' : 'Tambah Barang';
  String get editPocketItemTitle =>
      isEn ? 'Edit Item' : 'Edit Barang';
  String get addPocketItemTitle =>
      isEn ? 'Add Item to Pocket' : 'Tambah Barang ke Pocket';
  String get pocketItemNameLabel => isEn ? 'Item Name' : 'Nama Barang';
  String get pocketItemNameHint =>
      isEn ? 'e.g., Soap, Shampoo, Electricity' : 'Contoh: Sabun, Shampoo, Listrik';
  String get pocketItemPriceLabel => isEn ? 'Estimated Price' : 'Estimasi Harga';
  String get pocketItemLifespanLabel =>
      isEn ? 'Usage Lifespan' : 'Masa Pakai';
  String get pocketItemMarkDueNowTitle =>
      isEn ? 'Item Status' : 'Status Barang';
  String get pocketItemNeedToBuyChip =>
      isEn ? 'Need to Buy' : 'Butuh Dibeli';
  String get pocketItemAlreadyBoughtChip =>
      isEn ? 'Already Bought' : 'Sudah Dibeli';
  String get pocketItemNeedToBuyDesc => isEn
      ? 'Adds this price to the pocket target & locked funds immediately.'
      : 'Langsung menambah target & dana terkunci di pocket sesuai harga barang ini.';
  String get pocketItemAlreadyBoughtDesc => isEn
      ? 'Lifespan timer starts now and will auto-add to this pocket when it runs out.'
      : 'Masa pakai mulai dihitung sekarang dan otomatis masuk tagihan pocket saat habis.';
  String get quickAddPocketItemsLabel => isEn
      ? 'Items Bought (Auto-mark as Bought)'
      : 'Barang yang Dibeli (Otomatis tandai Sudah Dibeli)';
  String get quickAddPocketItemsHint => isEn
      ? 'Tap items included in this purchase to reset their lifespan automatically.'
      : 'Pilih barang yang dibeli pada transaksi ini agar masa pakainya langsung ter-reset.';
  String get pocketItemNameRequiredError =>
      isEn ? 'Item name cannot be empty.' : 'Nama barang tidak boleh kosong.';
  String get pocketItemsEmptyHint => isEn
      ? 'No items yet. Add consumables (e.g. Soap every 2 weeks, Shampoo every 1 month) to auto-add to this pocket bill when they run out.'
      : 'Belum ada rincian barang. Tambahkan barang habis pakai (mis. Sabun tiap 2 minggu, Shampoo tiap 1 bulan) agar otomatis menambah tagihan saat masa pakainya habis.';
  String pocketItemDueBadgeCount(int count) =>
      isEn ? '$count due' : '$count habis';
  String get pocketItemStatusDue =>
      isEn ? 'Needs Restock' : 'Perlu Beli';
  String pocketItemRemainingDays(int days) =>
      isEn ? '$days d left' : 'Sisa $days hr';
  String pocketItemRemainingDetailed({
    required int remainingDays,
    required int lifespanValue,
    required String lifespanUnit,
  }) {
    final cycle = pocketItemLifespanBadge(lifespanValue, lifespanUnit);
    if (remainingDays <= 0) {
      return isEn ? 'Due now • $cycle' : 'Habis sekarang • $cycle';
    }
    if (remainingDays == 1) {
      return isEn ? 'Due tomorrow • $cycle' : 'Habis besok • $cycle';
    }
    if (remainingDays >= 30) {
      final months = remainingDays ~/ 30;
      final remDays = remainingDays % 30;
      if (isEn) {
        final left = remDays == 0 ? '${months}mo left' : '${months}mo ${remDays}d left';
        return '$left • $cycle';
      }
      final left = remDays == 0
          ? 'Sisa $months bln lagi'
          : 'Sisa $months bln $remDays hr lagi';
      return '$left • $cycle';
    }
    return isEn
        ? '${remainingDays}d left • $cycle'
        : 'Sisa $remainingDays hr lagi • $cycle';
  }

  String recordAmountLessThanItemError(
    String itemName,
    String formattedAmount,
    String formattedItemPrice,
  ) =>
      isEn
          ? 'Amount ($formattedAmount) is less than "$itemName" ($formattedItemPrice).'
          : 'Nominal record ($formattedAmount) kurang dari harga $itemName ($formattedItemPrice).';

  String recordAmountLessThanSelectedItemsError(
    String formattedAmount,
    String formattedTotalItems,
  ) =>
      isEn
          ? 'Amount ($formattedAmount) is less than selected items total ($formattedTotalItems).'
          : 'Nominal record ($formattedAmount) kurang dari total barang terpilih ($formattedTotalItems).';

  String recordAmountLessThanPayLaterError(
    String name,
    String formattedAmount,
    String formattedRequired,
  ) =>
      isEn
          ? 'Amount ($formattedAmount) is less than $name bill ($formattedRequired).'
          : 'Nominal record ($formattedAmount) kurang dari tagihan $name ($formattedRequired).';

  // QuickAdd: Income Split Bill Participant Picker & Split Bill Discount
  String get quickAddReceivableParticipantsLabel => isEn
      ? 'Members Who Paid (Auto-mark Settled)'
      : 'Anggota yang Membayar (Otomatis tandai Lunas)';
  String get quickAddReceivableParticipantsHint => isEn
      ? 'Select friend(s) who paid you so their Split Bill status updates automatically.'
      : 'Pilih teman yang membayar agar status lunas pada Split Bill langsung terbarui.';
  String quickAddParticipantsInsufficientHint(String formattedRemaining) => isEn
      ? 'Members whose bill exceeds available record amount ($formattedRemaining) are automatically disabled.'
      : 'Anggota dengan tagihan melebihi sisa nominal record ($formattedRemaining) otomatis dinonaktifkan.';
  String recordAmountLessThanSelectedParticipantsError(
    String formattedAmount,
    String formattedRequired,
  ) =>
      isEn
          ? 'Amount ($formattedAmount) is less than selected members total ($formattedRequired).'
          : 'Nominal record ($formattedAmount) kurang dari total tagihan anggota terpilih ($formattedRequired).';
  String get inlineSplitNoFriendsHint => isEn
      ? 'No friends added yet. Type a friend name below to add.'
      : 'Belum ada teman ditambahkan. Ketik nama teman di bawah lalu tekan +.';
  String get renameParticipantDialogTitle =>
      isEn ? 'Edit Participant Name' : 'Ubah Nama Anggota';
  String get splitDiscountPercentHint => '30';
  String get splitDiscountRupiahHint => '105.000';
  String get splitDiscountFinalTotalChip =>
      isEn ? 'Final Total' : 'Total Akhir';
  String get splitDiscountFinalTotalLabel =>
      isEn ? 'Total After Discount' : 'Total Setelah Diskon';
  String get splitDiscountDistributionEqualChip =>
      isEn ? 'Split Discount Equally' : 'Diskon Rata / Orang';
  String get splitDiscountDistributionProportionalChip =>
      isEn ? 'Proportional Discount' : 'Diskon Proporsional';
  String get splitCustomNormalPriceHint =>
      isEn ? 'Normal price' : 'Harga normal';
  String splitFinalTotalExceedsSubtotalError(String formattedSubtotal) => isEn
      ? 'Total after discount cannot exceed normal total ($formattedSubtotal).'
      : 'Total setelah diskon tidak boleh melebihi total normal ($formattedSubtotal).';
  String splitCustomRemainingNormalHint(String formattedRemaining) => isEn
      ? 'Unassigned normal total: $formattedRemaining'
      : 'Sisa harga normal belum dibagi: $formattedRemaining';
  String get splitFillRemainingButton =>
      isEn ? 'Fill Rest' : 'Isi Sisa';
  String splitDiscountSummaryLine({
    required String formattedDiscount,
    required String formattedNetTotal,
    int? percent,
  }) {
    if (percent != null && percent > 0) {
      return isEn
          ? 'Discount $percent% (-$formattedDiscount) → Net: $formattedNetTotal'
          : 'Diskon $percent% (-$formattedDiscount) → Total Bayar: $formattedNetTotal';
    }
    return isEn
        ? 'Discount -$formattedDiscount → Net: $formattedNetTotal'
        : 'Diskon -$formattedDiscount → Total Bayar: $formattedNetTotal';
  }

  String splitCustomSubtotalMismatchWithDiscountError(
    String formattedSubtotal,
  ) =>
      isEn
          ? 'Total member prices before discount must equal $formattedSubtotal.'
          : 'Total nominal peserta sebelum diskon harus sama dengan $formattedSubtotal.';
  String pocketItemLifespanBadge(int value, String unit) {
    final unitText = switch (unit.toUpperCase()) {
      'DAY' => isEn ? (value == 1 ? 'day' : 'days') : 'hari',
      'WEEK' => isEn ? (value == 1 ? 'wk' : 'wks') : 'mgg',
      'YEAR' => isEn ? (value == 1 ? 'yr' : 'yrs') : 'thn',
      _ => isEn ? (value == 1 ? 'mo' : 'mos') : 'bln',
    };
    return isEn ? 'Every $value $unitText' : 'Tiap $value $unitText';
  }

  String get restockItemButton => isEn ? 'Restock' : 'Sudah Dibeli';
  String get restockDialogTitle =>
      isEn ? 'Restock Item?' : 'Tandai Sudah Dibeli?';
  String restockDialogSubtitle(String name, String formattedAmount) => isEn
      ? 'Reset usage lifespan for "$name" ($formattedAmount) to the next cycle:'
      : 'Reset masa pakai "$name" ($formattedAmount) ke periode berikutnya:';
  String get restockOnlyOptionTitle =>
      isEn ? 'Reset Lifespan Only' : 'Reset Masa Pakai Saja';
  String get restockOnlyOptionSubtitle => isEn
      ? 'Resets the timer and clears the due bill without recording a new transaction.'
      : 'Mereset hitungan masa pakai & tagihan jatuh tempo tanpa mencatat transaksi baru.';
  String get restockWithExpenseOptionTitle =>
      isEn ? 'Restock + Record Expense' : 'Restock + Catat Pengeluaran';
  String restockWithExpenseOptionSubtitle(String formattedAmount) => isEn
      ? 'Records a $formattedAmount expense from a liquid account and deducts this pocket.'
      : 'Mencatat pengeluaran $formattedAmount dari akun likuid & memotong saldo pocket ini.';
  String pocketItemSavedSnackbar(String name) =>
      isEn ? 'Item "$name" saved.' : 'Barang "$name" disimpan.';
  String pocketItemDeletedSnackbar(String name) =>
      isEn ? 'Item "$name" deleted.' : 'Barang "$name" dihapus.';
  String pocketItemRestockedSnackbar(String name) => isEn
      ? '"$name" restocked. Lifespan timer reset.'
      : '"$name" ditandai sudah dibeli. Masa pakai direset.';

  // Pocket Transaction History & PayLater Sync
  String get pocketTransactionsSectionTitle =>
      isEn ? 'Pocket History' : 'Riwayat Pocket';
  String get payLaterTransactionsSectionTitle =>
      isEn ? 'PayLater Purchase History' : 'Riwayat Belanja PayLater';
  String get pocketTransactionsEmptyHint => isEn
      ? 'No transactions recorded in this pocket yet.'
      : 'Belum ada riwayat transaksi pada pocket ini.';
  String get payLaterTransactionsEmptyHint => isEn
      ? 'No PayLater purchases recorded yet. Purchases or reconciled items using PayLater will appear here.'
      : 'Belum ada riwayat belanja PayLater. Belanja atau penyesuaian saldo PayLater akan tampil di sini.';
  String get reconcileSyncPayLaterTitle => isEn
      ? 'Sync PayLater Pocket & Main Safe-to-Spend'
      : 'Sinkronkan ke Pocket PayLater & Main Pocket';
  String get reconcileSyncPayLaterSubtitle => isEn
      ? 'Automatically adjusts (or creates) the PayLater Reserve pocket so Safe-to-Spend reflects this debt change.'
      : 'Otomatis menambah/mengurangi (atau membuat) Pocket Cadangan PayLater agar Uang Bebas Pakai ikut terpotong.';
  String get reconcilePayLaterMerchantLabel =>
      isEn ? 'Item / Merchant (Optional)' : 'Barang / Merchant (Opsional)';
  String get reconcilePayLaterMerchantHint =>
      isEn ? 'e.g., Seblak, Olive, Monthly Installment' : 'Contoh: Seblak, Olive, Cicilan Belanja';
  String get initialDebtSyncPayLaterTitle => isEn
      ? 'Lock initial debt in PayLater Pocket'
      : 'Kunci utang awal di Pocket PayLater';
  String get initialDebtSyncPayLaterSubtitle => isEn
      ? 'Reserves funds in Cadangan PayLater immediately so Safe-to-Spend is accurate.'
      : 'Langsung mengunci dana di Cadangan PayLater agar Uang Bebas Pakai langsung akurat.';

  // QuickAdd: Inline Split Bill
  String get splitBillChipLabel => 'Split Bill';
  String get inlineSplitBillSectionTitle =>
      isEn ? 'Split Bill Settings' : 'Pengaturan Split Bill';
  String get inlineSplitBillTitleLabel =>
      isEn ? 'Split Bill Pocket Name' : 'Nama Pocket Split Bill';
  String get inlineSplitBillTitleHint =>
      isEn ? 'e.g., Dinner with Friends' : 'Contoh: Makan Bareng / Patungan';
  String get inlineSplitModeEqual => isEn ? 'Split Equally' : 'Bagi Rata';
  String get inlineSplitModeCustom => isEn ? 'Custom Amount' : 'Nominal Custom';
  String get inlineSplitOpenItemizedButton =>
      isEn ? 'Receipt / Per-Item Mode' : 'Mode Struk / Per Pesanan';
  String get inlineSplitNeedFriendsError => isEn
      ? 'Add at least 1 friend to create a Split Bill.'
      : 'Tambahkan minimal 1 teman untuk membuat Split Bill.';
  String get inlineSplitCustomTotalMismatchError => isEn
      ? 'Total participant shares must equal the transaction amount.'
      : 'Total pembagian peserta harus sama dengan nominal transaksi.';
  String get inlineSplitRequiresLiquidInfo => isEn
      ? 'Split Bill uses a Liquid account (bank/e-wallet/cash) so friend receivables are tracked cleanly.'
      : 'Split Bill menggunakan akun Likuid (bank/e-wallet/tunai) agar piutang teman tercatat rapi.';
  String splitBillRecordSavedSnackbar(String name, String formattedReceivable) =>
      isEn
          ? 'Split Bill "$name" saved (Receivable $formattedReceivable).'
          : 'Split Bill "$name" tersimpan (Piutang $formattedReceivable).';

  // QuickAdd & Detail: Separate Merchant, Note, Location + GPS
  String get merchantFieldLabel =>
      isEn ? 'Merchant / Title (Optional)' : 'Merchant / Nama Transaksi (Opsional)';
  String get merchantHintExpense =>
      isEn ? 'e.g., Pertamina Gas Station, Olive, Seblak' : 'Contoh: SPBU Pertamina, Olive, Seblak';
  String get merchantHintIncome =>
      isEn ? 'e.g., Monthly Salary, Freelance Client' : 'Contoh: Gaji Bulanan, Freelance';
  String get merchantHintTransfer =>
      isEn ? 'e.g., Pay Shopee PayLater, Top Up GoPay' : 'Contoh: Bayar Shopee PayLater, Top Up GoPay';
  String get descriptionFieldLabel =>
      isEn ? 'Note / Description (Optional)' : 'Catatan / Deskripsi (Opsional)';
  String get descriptionFieldHint =>
      isEn ? 'e.g., Full tank 4L, odo 12,450 km' : 'Contoh: Pertalite 4L full tank, KM 12.450';
  String get locationFieldLabel =>
      isEn ? 'Location (Optional)' : 'Lokasi (Opsional)';
  String get locationFieldHint =>
      isEn ? 'e.g., Sleman, Condongcatur' : 'Contoh: Sleman, Condongcatur';
  String get detectGpsLocationTooltip =>
      isEn ? 'Auto-fill from GPS' : 'Isi otomatis dari GPS';
  String get locationGpsDesktopSnackbar => isEn
      ? 'GPS auto-fill is only available on Android. Type a location or tap a recent chip.'
      : 'Auto-fill GPS hanya tersedia di Android. Ketik lokasi manual atau pilih lokasi terakhir.';
  String get locationGpsPermissionDeniedSnackbar => isEn
      ? 'Location permission denied. You can still type the location manually.'
      : 'Izin lokasi ditolak. Kamu tetap bisa mengetik lokasi secara manual.';
  String get locationGpsUnavailableSnackbar => isEn
      ? 'Could not detect GPS location right now. Make sure GPS is enabled.'
      : 'Lokasi GPS belum dapat dideteksi saat ini. Pastikan GPS aktif.';
  String get transactionDetailMerchantLabel =>
      isEn ? 'Merchant' : 'Merchant';
  String get transactionDetailDescriptionLabel =>
      isEn ? 'Note / Description' : 'Catatan / Deskripsi';
  String get transactionDetailLocationLabel =>
      isEn ? 'Location' : 'Lokasi';
  String get inlineSplitAddFriendHint =>
      isEn ? 'Add friend name...' : 'Tambah nama teman...';
  String get inlineSplitTotalReceivableLabel =>
      isEn ? 'Friends Receivable' : 'Piutang Teman';
}

class AppStringsDelegate extends LocalizationsDelegate<AppStrings> {
  const AppStringsDelegate();

  @override
  bool isSupported(Locale locale) =>
      locale.languageCode == 'id' || locale.languageCode == 'en';

  @override
  Future<AppStrings> load(Locale locale) {
    return SynchronousFuture<AppStrings>(AppStrings.forLocale(locale));
  }

  @override
  bool shouldReload(covariant LocalizationsDelegate<AppStrings> old) => false;
}
