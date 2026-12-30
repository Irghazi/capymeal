import 'package:material_ui/material_ui.dart';

import '../../../core/constants/asset_paths.dart';
import '../../../core/services/sound_haptic_service.dart';
import '../../../core/theme/capymeal_tokens.dart';
import '../../../data/models/models.dart';
import '../../../data/repositories/daily_tracker_repository.dart';
import '../../../data/seed/master_seed_data.dart';
import '../../state/app_update_controller.dart';
import '../../state/capymeal_session_controller.dart';
import '../../state/daily_tracker_controller.dart';
import '../../widgets/app_update_modal.dart';
import '../../widgets/clay_components.dart';
import '../../widgets/clay_modal.dart';
import '../../widgets/open_dataset_modal.dart';

class _SettingsTile {
  final String title;
  final String description;
  final IconData icon;
  final Color iconBg;
  final Color iconFg;
  final String? badgeText;
  final Color? badgeBg;
  final Color? badgeFg;
  final VoidCallback onTap;

  const _SettingsTile({
    required this.title,
    required this.description,
    required this.icon,
    required this.iconBg,
    this.iconFg = CapyColors.primaryForest,
    this.badgeText,
    this.badgeBg,
    this.badgeFg,
    required this.onTap,
  });
}

/// Screen `10_Pengaturan` — SmartFi-inspired 2-column Bento Grid with
/// centered blurred Claymorphism detail modals & in-app APK updater.
class SettingsScreen extends StatelessWidget {
  final CapyMealSessionController sessionController;
  final DailyTrackerController trackerController;
  final AppUpdateController updateController;
  final VoidCallback onEditPreferences;
  final SoundHapticService? soundService;

  const SettingsScreen({
    super.key,
    required this.sessionController,
    required this.trackerController,
    required this.updateController,
    required this.onEditPreferences,
    this.soundService,
  });

  SoundHapticService get _sfx => soundService ?? SoundHapticService.instance;

  Future<void> _openProfileModal(
    BuildContext context,
    UserProfile profile,
  ) {
    return ClayModal.show<void>(
      context,
      title: 'Profil & Target Gizi',
      soundService: _sfx,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Image.asset(
                  AssetPaths.logo,
                  width: 52,
                  height: 52,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      profile.fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: CapyColors.primaryForest,
                      ),
                    ),
                    Text(
                      profile.email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: CapyColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClayCard(
            variant: ClaySurfaceVariant.oat,
            padding: const EdgeInsets.all(14),
            borderRadius: CapyRadii.tile,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Target: ${_fmtNum(profile.targetCalories)} kkal/hari',
                  style: CapyMealTheme.tabular(
                    const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: CapyColors.primaryForest,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Makro: ${profile.targetProteinG}P • ${profile.targetCarbsG}K • ${profile.targetFatG}L  |  Budget: Rp${(profile.dailyBudgetIdr / 1000).round()}rb/hr',
                  style: const TextStyle(
                    fontSize: 12,
                    color: CapyColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          ClayButton(
            label: 'Ubah Profil & Preferensi',
            soundService: _sfx,
            onPressed: () {
              Navigator.of(context).pop();
              onEditPreferences();
            },
          ),
        ],
      ),
    );
  }

  Future<void> _openConstraintsModal(
    BuildContext context,
    UserProfile profile,
  ) {
    final selected = profile.healthConstraints.toSet();
    return ClayModal.show<void>(
      context,
      title: 'Pantangan & Alergi',
      soundService: _sfx,
      child: StatefulBuilder(
        builder: (ctx, setModalState) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: MasterSeedData.healthConstraints.map((c) {
                final isOn = selected.contains(c.id);
                return ClayChip(
                  label: c.name,
                  selected: isOn,
                  soundService: _sfx,
                  onTap: () => setModalState(() {
                    if (isOn) {
                      selected.remove(c.id);
                    } else {
                      selected.add(c.id);
                    }
                  }),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            ClayButton(
              label: 'Simpan Pantangan',
              soundService: _sfx,
              onPressed: () async {
                await sessionController
                    .updateHealthConstraints(selected.toList());
                final updated = sessionController.profile;
                if (updated != null) {
                  await trackerController.loadForProfile(updated);
                }
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openAudioModal(BuildContext context, UserProfile profile) {
    return ClayModal.show<void>(
      context,
      title: 'Efek Suara & Getar',
      soundService: _sfx,
      child: AnimatedBuilder(
        animation: _sfx,
        builder: (ctx, _) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Suara Klik',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: CapyColors.primaryForest,
                    ),
                  ),
                ),
                ClayToggle(
                  value: _sfx.soundClickEnabled,
                  semanticLabel: 'Suara Klik',
                  soundService: _sfx,
                  onChanged: (next) async {
                    await _sfx.setSoundClick(next);
                    await sessionController.updateSettings(
                      profile.settings.copyWith(soundClick: next),
                    );
                  },
                ),
              ],
            ),
            const Divider(height: 8),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Suara Kapi AI',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: CapyColors.primaryForest,
                    ),
                  ),
                ),
                ClayToggle(
                  value: _sfx.soundChatEnabled,
                  semanticLabel: 'Suara Kapi AI',
                  soundService: _sfx,
                  onChanged: (next) async {
                    await _sfx.setSoundChat(next);
                    await sessionController.updateSettings(
                      profile.settings.copyWith(soundChat: next),
                    );
                  },
                ),
              ],
            ),
            const Divider(height: 8),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Getaran Sentuh',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: CapyColors.primaryForest,
                    ),
                  ),
                ),
                ClayToggle(
                  value: _sfx.hapticEnabled,
                  semanticLabel: 'Getaran Sentuh',
                  soundService: _sfx,
                  onChanged: (next) async {
                    await _sfx.setHaptic(next);
                    await sessionController.updateSettings(
                      profile.settings.copyWith(haptic: next),
                    );
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openRemindersModal(BuildContext context, UserProfile profile) {
    var items = List<ReminderSetting>.from(profile.settings.reminders);
    return ClayModal.show<void>(
      context,
      title: 'Pengingat Makan',
      soundService: _sfx,
      child: StatefulBuilder(
        builder: (ctx, setModalState) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < items.length; i++) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${_reminderName(items[i].mealSlot)} • ${items[i].timeHm}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: CapyColors.primaryForest,
                      ),
                    ),
                  ),
                  ClayToggle(
                    value: items[i].enabled,
                    semanticLabel: _reminderName(items[i].mealSlot),
                    soundService: _sfx,
                    onChanged: (next) {
                      setModalState(() {
                        items = [
                          for (var j = 0; j < items.length; j++)
                            if (j == i)
                              ReminderSetting(
                                mealSlot: items[j].mealSlot,
                                timeHm: items[j].timeHm,
                                enabled: next,
                              )
                            else
                              items[j],
                        ];
                      });
                    },
                  ),
                ],
              ),
              if (i < items.length - 1) const Divider(height: 8),
            ],
            const SizedBox(height: 14),
            ClayButton(
              label: 'Simpan Pengingat',
              soundService: _sfx,
              onPressed: () async {
                await sessionController.updateSettings(
                  profile.settings.copyWith(reminders: items),
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openRecoveryModal(BuildContext context) {
    return ClayModal.show<void>(
      context,
      title: 'Mode Penyeimbang',
      soundService: _sfx,
      child: AnimatedBuilder(
        animation: sessionController,
        builder: (ctx, _) {
          final current = sessionController.profile;
          if (current == null) return const SizedBox.shrink();
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Penyeimbang Otomatis',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: CapyColors.primaryForest,
                      ),
                    ),
                  ),
                  ClayToggle(
                    value: current.settings.autoRecovery,
                    semanticLabel: 'Penyeimbang Otomatis',
                    soundService: _sfx,
                    onChanged: (next) async {
                      await sessionController.updateSettings(
                        current.settings.copyWith(autoRecovery: next),
                      );
                      final updated = sessionController.profile;
                      if (updated != null) {
                        await trackerController.loadForProfile(updated);
                      }
                    },
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'Jika kalori harian berlebih lebih dari 200 kkal, selisihnya dibagi ringan ke 2–3 hari berikutnya tanpa melanggar batas aman tubuh.',
                style: TextStyle(
                  fontSize: 12,
                  color: CapyColors.textMuted,
                  height: 1.4,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _openUpdateModal(BuildContext context) {
    return ClayModal.show<void>(
      context,
      title: 'Pembaruan Aplikasi',
      soundService: _sfx,
      child: AnimatedBuilder(
        animation: updateController,
        builder: (ctx, _) {
          final isChecking = updateController.status == AppUpdateStatus.checking;
          final hasUpdate = updateController.hasUpdate;
          final isNotConfigured =
              updateController.status == AppUpdateStatus.notConfigured;

          final statusLabel = isChecking
              ? 'Mengecek'
              : (hasUpdate
                  ? 'v${updateController.updateInfo!.latestVersion}'
                  : (isNotConfigured ? 'Belum Diatur' : 'Terbaru'));

          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClayCard(
                variant: hasUpdate
                    ? ClaySurfaceVariant.recovery
                    : ClaySurfaceVariant.sageTint,
                padding: const EdgeInsets.all(14),
                borderRadius: CapyRadii.tile,
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Versi Terpasang: ${updateController.currentVersion.displayLabel}',
                            style: CapyMealTheme.tabular(
                              const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: CapyColors.primaryForest,
                              ),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            hasUpdate
                                ? 'Versi baru siap diunduh dan dipasang tanpa uninstall.'
                                : 'Pembaruan langsung dicek dari Firebase app_config/android.',
                            style: const TextStyle(
                              fontSize: 11,
                              color: CapyColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: hasUpdate
                            ? CapyColors.recoveryAccent
                            : CapyColors.surfaceCard,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        statusLabel,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: hasUpdate
                              ? CapyColors.bgCanvas
                              : CapyColors.primaryForest,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (updateController.errorMessage != null && !hasUpdate) ...[
                const SizedBox(height: 10),
                Text(
                  updateController.errorMessage!,
                  style: const TextStyle(
                    fontSize: 11,
                    color: CapyColors.textMuted,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              ClayButton(
                label: hasUpdate ? 'Update Sekarang' : 'Cek Pembaruan',
                isLoading: isChecking,
                soundService: _sfx,
                onPressed: () async {
                  if (hasUpdate) {
                    Navigator.of(ctx).pop();
                    await AppUpdateModal.show(
                      context,
                      controller: updateController,
                      soundService: _sfx,
                    );
                    return;
                  }
                  final result =
                      await updateController.checkForUpdate(manual: true);
                  if (!ctx.mounted) return;
                  if (result == AppUpdateStatus.available ||
                      result == AppUpdateStatus.readyToInstall) {
                    Navigator.of(ctx).pop();
                    await AppUpdateModal.show(
                      context,
                      controller: updateController,
                      soundService: _sfx,
                    );
                  }
                },
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _openSyncWidgetModal(BuildContext context) {
    final (syncTitle, syncDesc) = switch (trackerController.syncState) {
      SyncState.synced => (
          'Tersinkron ke Firebase',
          'Catatan makan & profil sudah tersimpan di perangkat dan cloud.'
        ),
      SyncState.pendingSync => (
          'Menunggu Sinyal',
          'Data offline aman tersimpan lokal dan akan otomatis tersinkron saat online.'
        ),
      SyncState.localOnly => (
          'Tersimpan Lokal',
          'Data tersimpan aman di cache perangkat bersama jembatan Widget 4x2.'
        ),
    };

    return ClayModal.show<void>(
      context,
      title: 'Sinkron & Widget 4x2',
      soundService: _sfx,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClayCard(
            variant: ClaySurfaceVariant.sageTint,
            padding: const EdgeInsets.all(14),
            borderRadius: CapyRadii.tile,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  syncTitle,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: CapyColors.primaryForest,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  syncDesc,
                  style: const TextStyle(
                    fontSize: 12,
                    color: CapyColors.textMuted,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Cache Widget Beranda 4x2 otomatis diperbarui setiap kali kamu mencatat makan agar tampil instan.',
            style: TextStyle(
              fontSize: 12,
              color: CapyColors.textMuted,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final confirm = await ClayModal.show<bool>(
      context,
      title: 'Konfirmasi Keluar',
      soundService: _sfx,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Apakah kamu yakin ingin keluar dari akun CapyMeal di perangkat ini?',
            style: TextStyle(
              fontSize: 13,
              color: CapyColors.textMuted,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: ClayButton(
                  label: 'Batal',
                  variant: ClayButtonVariant.secondary,
                  soundService: _sfx,
                  onPressed: () => Navigator.of(context).pop(false),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ClayButton(
                  label: 'Keluar',
                  variant: ClayButtonVariant.danger,
                  soundService: _sfx,
                  onPressed: () => Navigator.of(context).pop(true),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    if (confirm == true) {
      trackerController.clear();
      await sessionController.signOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        sessionController,
        trackerController,
        updateController,
        _sfx,
      ]),
      builder: (context, _) {
        final profile = sessionController.profile;
        if (profile == null) return const SizedBox.shrink();

        final isAudioOn = _sfx.soundClickEnabled || _sfx.soundChatEnabled;
        final activeReminders =
            profile.settings.reminders.where((r) => r.enabled).length;
        final hasUpdate = updateController.hasUpdate;
        final syncLabel = switch (trackerController.syncState) {
          SyncState.synced => 'Tersinkron',
          SyncState.pendingSync => 'Antrean',
          SyncState.localOnly => 'Lokal',
        };

        final tiles = <_SettingsTile>[
          _SettingsTile(
            title: 'Profil & Target',
            description:
                '${profile.fullName.split(' ').first} • ${_fmtNum(profile.targetCalories)} kkal/hr',
            icon: Icons.person_outline_rounded,
            iconBg: CapyColors.surfaceSageTint,
            badgeText: 'Ubah',
            onTap: () => _openProfileModal(context, profile),
          ),
          _SettingsTile(
            title: 'Pantangan',
            description: profile.healthConstraints.isEmpty
                ? 'Belum ada pantangan aktif'
                : profile.healthConstraints
                    .take(2)
                    .map(CapyMealSessionController.constraintLabel)
                    .join(', '),
            icon: Icons.shield_outlined,
            iconBg: CapyColors.surfaceRaised,
            badgeText: '${profile.healthConstraints.length} Aktif',
            onTap: () => _openConstraintsModal(context, profile),
          ),
          _SettingsTile(
            title: 'Efek Suara',
            description: isAudioOn
                ? 'Suara klik & Kapi AI aktif'
                : 'Semua suara dimatikan',
            icon: isAudioOn
                ? Icons.volume_up_rounded
                : Icons.volume_off_rounded,
            iconBg: CapyColors.surfaceSageTint,
            badgeText: isAudioOn ? 'Aktif' : 'Hening',
            onTap: () => _openAudioModal(context, profile),
          ),
          _SettingsTile(
            title: 'Pengingat',
            description: '$activeReminders jadwal • Pagi, Siang, Malam',
            icon: Icons.notifications_none_rounded,
            iconBg: CapyColors.recoveryBg,
            iconFg: CapyColors.recoveryText,
            badgeText: activeReminders > 0 ? 'Aktif' : 'Off',
            onTap: () => _openRemindersModal(context, profile),
          ),
          _SettingsTile(
            title: 'Penyeimbang',
            description: profile.settings.autoRecovery
                ? 'Bagi surplus otomatis anti-stres'
                : 'Mode penyeimbang dimatikan',
            icon: Icons.balance_rounded,
            iconBg: CapyColors.recoveryBg,
            iconFg: CapyColors.recoveryText,
            badgeText: profile.settings.autoRecovery ? 'Otomatis' : 'Nonaktif',
            onTap: () => _openRecoveryModal(context),
          ),
          _SettingsTile(
            title: 'Pembaruan App',
            description: hasUpdate
                ? 'Versi v${updateController.updateInfo!.latestVersion} siap dipasang'
                : '${updateController.currentVersion.displayLabel} • Cek rilis baru',
            icon: Icons.system_update_rounded,
            iconBg: hasUpdate
                ? CapyColors.recoveryBg
                : CapyColors.surfaceSageTint,
            iconFg: hasUpdate
                ? CapyColors.recoveryText
                : CapyColors.primaryForest,
            badgeText: hasUpdate ? 'Update' : 'Cek',
            badgeBg:
                hasUpdate ? CapyColors.recoveryAccent : CapyColors.surfaceRaised,
            badgeFg:
                hasUpdate ? CapyColors.bgCanvas : CapyColors.primaryForest,
            onTap: () => _openUpdateModal(context),
          ),
          _SettingsTile(
            title: 'Sinkron & Widget',
            description: 'Cache offline & Widget Beranda 4x2',
            icon: Icons.cloud_done_outlined,
            iconBg: CapyColors.surfaceSageTint,
            badgeText: syncLabel,
            onTap: () => _openSyncWidgetModal(context),
          ),
          _SettingsTile(
            title: 'Dataset Terbuka',
            description: '100 profil gizi & 120 pangan TKPI RI',
            icon: Icons.dataset_outlined,
            iconBg: CapyColors.surfaceSageTint,
            badgeText: '100+120',
            onTap: () => OpenDatasetModal.show(
              context,
              soundService: _sfx,
            ),
          ),
          _SettingsTile(
            title: 'Keluar Akun',
            description: 'Akhiri sesi CapyMeal di perangkat ini',
            icon: Icons.logout_rounded,
            iconBg: CapyColors.alertBg,
            iconFg: CapyColors.alertAccent,
            onTap: () => _confirmLogout(context),
          ),
        ];

        final rows = <Widget>[];
        for (var i = 0; i < tiles.length; i += 2) {
          final left = tiles[i];
          final right = i + 1 < tiles.length ? tiles[i + 1] : null;
          rows.add(
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _ClaySettingsGridCard(
                        item: left,
                        soundService: _sfx,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: right != null
                          ? _ClaySettingsGridCard(
                              item: right,
                              soundService: _sfx,
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        return SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 112),
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: CapyColors.surfaceCard,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xCCFFFFFF)),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x18314C3B),
                          offset: Offset(0, 6),
                          blurRadius: 12,
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.settings_rounded,
                      size: 22,
                      color: CapyColors.primaryForest,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Pengaturan',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: CapyColors.primaryForest,
                          ),
                        ),
                        SizedBox(height: 1),
                        Text(
                          'Ketuk kartu untuk membuka detail pengaturan',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: CapyColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ...rows,
            ],
          ),
        );
      },
    );
  }

  String _reminderName(String slot) => switch (slot) {
        'breakfast' => 'Sarapan',
        'lunch' => 'Makan Siang',
        'dinner' => 'Makan Malam',
        _ => slot,
      };

  String _fmtNum(int n) {
    final s = n.toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
      buf.write(s[i]);
    }
    return buf.toString();
  }
}

class _ClaySettingsGridCard extends StatelessWidget {
  final _SettingsTile item;
  final SoundHapticService soundService;

  const _ClaySettingsGridCard({
    required this.item,
    required this.soundService,
  });

  @override
  Widget build(BuildContext context) {
    return ClayCard(
      padding: const EdgeInsets.all(13),
      borderRadius: CapyRadii.tile,
      soundService: soundService,
      onTap: item.onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: item.iconBg,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(item.icon, size: 20, color: item.iconFg),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Align(
                  alignment: Alignment.topRight,
                  child: item.badgeText != null
                      ? Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: item.badgeBg ?? CapyColors.surfaceRaised,
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Text(
                            item.badgeText!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: item.badgeFg ?? CapyColors.primaryForest,
                            ),
                          ),
                        )
                      : const Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: CapyColors.textMuted,
                        ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            item.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: CapyColors.primaryForest,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            item.description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11,
              color: CapyColors.textMuted,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}
