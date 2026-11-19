import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/models/cycle_settings_model.dart';
import '../../../core/providers/finance_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import 'widgets/live_simulation_preview_card.dart';

class CycleSettingsScreen extends ConsumerStatefulWidget {
  const CycleSettingsScreen({super.key});

  @override
  ConsumerState<CycleSettingsScreen> createState() => _CycleSettingsScreenState();
}

class _CycleSettingsScreenState extends ConsumerState<CycleSettingsScreen> {
  final TextEditingController _durationController = TextEditingController();

  bool _initialized = false;
  bool _isSaving = false;
  int _lastValidDurationDays = 14;
  String _draftTriggerMode = 'EVENT_DRIVEN';
  int _draftFixedDay = 25;

  @override
  void dispose() {
    _durationController.dispose();
    super.dispose();
  }

  void _initFromSettings(CycleSettingsModel settings) {
    if (_initialized) return;
    _initialized = true;
    _lastValidDurationDays = settings.cycleDurationDays.clamp(1, 365);
    _durationController.text = _lastValidDurationDays.toString();
    _draftTriggerMode = settings.triggerMode;
    _draftFixedDay = (settings.fixedDayOfMonth ?? 25).clamp(1, 31);
  }

  int? get _parsedDuration {
    final text = _durationController.text.trim();
    if (text.isEmpty) return null;
    final parsed = int.tryParse(text);
    if (parsed == null || parsed < 1 || parsed > 365) return null;
    return parsed;
  }

  String? get _durationErrorText {
    final text = _durationController.text.trim();
    if (text.isEmpty) {
      return 'Durasi siklus wajib diisi (1–365 hari)';
    }
    final parsed = int.tryParse(text);
    if (parsed == null || parsed < 1 || parsed > 365) {
      return 'Masukkan angka antara 1 sampai 365 hari';
    }
    return null;
  }

  void _selectPreset(int days) {
    setState(() {
      _lastValidDurationDays = days;
      _durationController.text = days.toString();
      _durationController.selection = TextSelection.fromPosition(
        TextPosition(offset: _durationController.text.length),
      );
    });
  }

  Future<void> _handleSave() async {
    final validDuration = _parsedDuration;
    if (validDuration == null || _isSaving) return;

    setState(() => _isSaving = true);
    try {
      final repo = ref.read(financeRepositoryProvider);
      final now = ref.read(currentTimeProvider);

      await repo.saveCycleSettings(
        cycleDurationDays: validDuration,
        triggerMode: _draftTriggerMode,
        fixedDayOfMonth: _draftTriggerMode == 'FIXED_DATE' ? _draftFixedDay : null,
        referenceTimestamp: now,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              _draftTriggerMode == 'FIXED_DATE'
                  ? 'Siklus $validDuration hari (Tanggal $_draftFixedDay) disimpan'
                  : 'Siklus $validDuration hari (Berbasis Pemasukan) disimpan',
            ),
            duration: const Duration(seconds: 2),
          ),
        );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Gagal menyimpan pengaturan: $e'),
            backgroundColor: AppColors.deficitAlert,
          ),
        );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cycleAsync = ref.watch(cycleSettingsStreamProvider);
    final pocketsAsync = ref.watch(pocketsStreamProvider);
    final engine = ref.watch(recalculationEngineProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengaturan Siklus'),
      ),
      body: cycleAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Text(
              'Gagal memuat pengaturan siklus: $err',
              style: const TextStyle(color: AppColors.deficitAlert),
              textAlign: TextAlign.center,
            ),
          ),
        ),
        data: (settings) {
          _initFromSettings(settings);

          final parsed = _parsedDuration;
          final effectiveDuration = parsed ?? _lastValidDurationDays;
          final isValid = parsed != null;
          final ratioDescription = engine.describeAutoCycleRatio(effectiveDuration);
          final pockets = pocketsAsync.valueOrNull ?? const [];
          final simulations = engine.simulateObligationCuts(
            pockets: pockets,
            cycleDurationDays: effectiveDuration,
          );

          return Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildDurationSection(
                        effectiveDuration: effectiveDuration,
                        ratioDescription: ratioDescription,
                      ),
                      const SizedBox(height: 20),
                      _buildTriggerModeSection(),
                      const SizedBox(height: 20),
                      LiveSimulationPreviewCard(
                        cycleDurationDays: effectiveDuration,
                        simulations: simulations,
                      ),
                    ],
                  ),
                ),
              ),
              SafeArea(
                top: false,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                  decoration: const BoxDecoration(
                    color: AppColors.surfaceCard,
                    border: Border(
                      top: BorderSide(color: AppColors.surfaceBorder),
                    ),
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      key: const Key('btn_save_cycle_settings'),
                      onPressed: (isValid && !_isSaving) ? _handleSave : null,
                      child: _isSaving
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Simpan Pengaturan Siklus'),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildDurationSection({
    required int effectiveDuration,
    required String ratioDescription,
  }) {
    final parsed = _parsedDuration;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.softContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.calendar_month_rounded,
                  color: AppColors.softContainerText,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Durasi Siklus Pemasukan',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Menentukan batas belanja harian & rasio potong otomatis',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _DurationPresetChip(
                key: const Key('preset_14_days'),
                label: '14 Hari',
                sublabel: '50% target',
                selected: parsed == 14,
                onTap: () => _selectPreset(14),
              ),
              _DurationPresetChip(
                key: const Key('preset_30_days'),
                label: '30 Hari',
                sublabel: '100% target',
                selected: parsed == 30,
                onTap: () => _selectPreset(30),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            key: const Key('input_cycle_duration'),
            controller: _durationController,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(3),
            ],
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
            decoration: InputDecoration(
              labelText: 'Atau masukkan durasi kustom',
              hintText: 'Contoh: 23',
              suffixText: 'Hari',
              errorText: _durationErrorText,
            ),
            onChanged: (value) {
              setState(() {
                final next = int.tryParse(value.trim());
                if (next != null && next >= 1 && next <= 365) {
                  _lastValidDurationDays = next;
                }
              });
            },
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.softContainer.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  size: 16,
                  color: AppColors.softContainerText,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Rasio otomatis aktif ($effectiveDuration hari): $ratioDescription per pemasukan.',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.softContainerText,
                      fontFeatures: [FontFeature.tabularFigures()],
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

  Widget _buildTriggerModeSection() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.softContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.bolt_rounded,
                  color: AppColors.softContainerText,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Mode Pemicu Siklus',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Pilih kapan rentang siklus baru mulai dihitung',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _TriggerModeOptionCard(
            key: const Key('mode_event_driven'),
            title: 'Berbasis Pemasukan (Event-Driven)',
            subtitle: 'Siklus langsung di-reset setiap pemasukan utama dicatat. Cocok untuk jadwal gajian fleksibel.',
            selected: _draftTriggerMode == 'EVENT_DRIVEN',
            onTap: () {
              setState(() => _draftTriggerMode = 'EVENT_DRIVEN');
            },
          ),
          const SizedBox(height: 10),
          _TriggerModeOptionCard(
            key: const Key('mode_fixed_date'),
            title: 'Tanggal Tetap Bulanan (Fixed Date)',
            subtitle: 'Siklus selalu mengikuti tanggal gajian tetap tiap bulan.',
            selected: _draftTriggerMode == 'FIXED_DATE',
            onTap: () {
              setState(() => _draftTriggerMode = 'FIXED_DATE');
            },
          ),
          if (_draftTriggerMode == 'FIXED_DATE') ...[
            const SizedBox(height: 14),
            DropdownButtonFormField<int>(
              key: const Key('fixed_day_picker'),
              initialValue: _draftFixedDay,
              decoration: const InputDecoration(
                labelText: 'Tanggal Gajian Tetap (1–31)',
                prefixIcon: Icon(Icons.event_repeat_rounded, color: AppColors.primaryAction),
              ),
              items: List.generate(
                31,
                (index) {
                  final day = index + 1;
                  return DropdownMenuItem<int>(
                    value: day,
                    child: Text(
                      'Tanggal $day setiap bulan',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  );
                },
              ),
              onChanged: (value) {
                if (value != null) {
                  setState(() => _draftFixedDay = value);
                }
              },
            ),
            if (_draftFixedDay >= 29) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.warningIndicator.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.tips_and_updates_outlined,
                      size: 16,
                      color: AppColors.warningIndicator,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Pada bulan pendek (seperti Februari 28/29 hari atau April 30 hari), tanggal $_draftFixedDay otomatis disesuaikan ke hari terakhir bulan tersebut.',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.warningIndicator,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _DurationPresetChip extends StatelessWidget {
  final String label;
  final String sublabel;
  final bool selected;
  final VoidCallback onTap;

  const _DurationPresetChip({
    super.key,
    required this.label,
    required this.sublabel,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadii.control),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryAction : AppColors.backgroundCanvas,
          borderRadius: BorderRadius.circular(AppRadii.control),
          border: Border.all(
            color: selected ? AppColors.primaryAction : AppColors.surfaceBorder,
            width: 1.5,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: selected ? Colors.white : AppColors.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 2),
            Text(
              sublabel,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: selected
                    ? Colors.white.withValues(alpha: 0.9)
                    : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TriggerModeOptionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _TriggerModeOptionCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadii.control),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.softContainer.withValues(alpha: 0.65)
              : AppColors.backgroundCanvas,
          borderRadius: BorderRadius.circular(AppRadii.control),
          border: Border.all(
            color: selected ? AppColors.primaryAction : AppColors.surfaceBorder,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                size: 20,
                color: selected ? AppColors.primaryAction : AppColors.textMuted,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: selected
                          ? AppColors.softContainerText
                          : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
