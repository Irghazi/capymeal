import 'package:material_ui/material_ui.dart';

import '../../core/services/sound_haptic_service.dart';
import '../../core/theme/capymeal_tokens.dart';
import '../state/app_update_controller.dart';
import 'clay_components.dart';
import 'clay_modal.dart';

/// Claymorphism modal for downloading & installing Android APK updates in-place.
class AppUpdateModal extends StatelessWidget {
  final AppUpdateController controller;
  final SoundHapticService? soundService;

  const AppUpdateModal({
    super.key,
    required this.controller,
    this.soundService,
  });

  static Future<void> show(
    BuildContext context, {
    required AppUpdateController controller,
    SoundHapticService? soundService,
  }) {
    final sfx = soundService ?? SoundHapticService.instance;
    sfx.playClick();
    return ClayModal.show<void>(
      context,
      title: controller.isForceRequired
          ? 'Pembaruan Wajib'
          : 'Pembaruan Tersedia',
      barrierDismissible: !controller.isForceRequired,
      soundService: sfx,
      child: AppUpdateModal(
        controller: controller,
        soundService: sfx,
      ),
    );
  }

  String _formatBytes(int bytes) {
    if (bytes <= 0) return '0 B';
    final mb = bytes / (1024 * 1024);
    if (mb >= 1) return '${mb.toStringAsFixed(1)} MB';
    return '${(bytes / 1024).toStringAsFixed(0)} KB';
  }

  @override
  Widget build(BuildContext context) {
    final sfx = soundService ?? SoundHapticService.instance;

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final info = controller.updateInfo;
        final isForce = controller.isForceRequired;
        final isDownloading = controller.status == AppUpdateStatus.downloading;
        final isNeedsPermission =
            controller.status == AppUpdateStatus.needsPermission;
        final isReadyToInstall =
            controller.status == AppUpdateStatus.readyToInstall;
        final hasError = controller.status == AppUpdateStatus.error &&
            controller.errorMessage != null;
        final progress = controller.downloadProgress;

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClayCard(
              variant: ClaySurfaceVariant.sageTint,
              padding: const EdgeInsets.all(14),
              borderRadius: CapyRadii.tile,
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: CapyColors.primaryForest,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.system_update_rounded,
                      color: CapyColors.bgCanvas,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'CapyMeal Android',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: CapyColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          info != null
                              ? 'v${controller.currentVersion.versionName} → v${info.latestVersion}'
                              : controller.currentVersion.displayLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: CapyMealTheme.tabular(
                            const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: CapyColors.primaryForest,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (info != null && info.releaseNotes.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text(
                'Yang baru di versi ini',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: CapyColors.textMuted,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: CapyColors.surfaceRaised,
                  borderRadius: BorderRadius.circular(CapyRadii.input),
                ),
                child: Text(
                  info.releaseNotes,
                  style: const TextStyle(
                    fontSize: 12,
                    color: CapyColors.primaryForest,
                    height: 1.4,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 14),
            if (isDownloading) ...[
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Mengunduh pembaruan...',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: CapyColors.primaryForest,
                      ),
                    ),
                  ),
                  Text(
                    progress != null
                        ? '${(progress * 100).round()}%'
                        : _formatBytes(controller.receivedBytes),
                    style: CapyMealTheme.tabular(
                      const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: CapyColors.primaryForest,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClayProgressBar(
                progress: progress ?? 0.35,
                fillColor: CapyColors.primaryForest,
              ),
              const SizedBox(height: 6),
              Text(
                controller.totalBytes > 0
                    ? '${_formatBytes(controller.receivedBytes)} / ${_formatBytes(controller.totalBytes)}'
                    : 'Terunduh ${_formatBytes(controller.receivedBytes)}',
                style: const TextStyle(
                  fontSize: 11,
                  color: CapyColors.textMuted,
                ),
              ),
              const SizedBox(height: 14),
              ClayButton(
                label: 'Batalkan Unduhan',
                variant: ClayButtonVariant.secondary,
                soundService: sfx,
                onPressed: controller.cancelDownload,
              ),
            ] else if (isNeedsPermission) ...[
              ClayCard(
                variant: ClaySurfaceVariant.recovery,
                padding: const EdgeInsets.all(12),
                borderRadius: CapyRadii.input,
                child: const Text(
                  'File APK sudah siap! Aktifkan izin "Izinkan dari sumber ini" untuk CapyMeal di Pengaturan Android, lalu kembali dan tekan Lanjutkan Instal.',
                  style: TextStyle(
                    fontSize: 12,
                    color: CapyColors.recoveryText,
                    height: 1.4,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              ClayButton(
                label: 'Buka Pengaturan Izin',
                variant: ClayButtonVariant.sage,
                soundService: sfx,
                onPressed: controller.openInstallPermissionSettings,
              ),
              const SizedBox(height: 8),
              ClayButton(
                label: 'Lanjutkan Instal',
                soundService: sfx,
                onPressed: controller.retryInstall,
              ),
            ] else if (isReadyToInstall) ...[
              ClayCard(
                variant: ClaySurfaceVariant.sageTint,
                padding: const EdgeInsets.all(12),
                borderRadius: CapyRadii.input,
                child: const Text(
                  'Pembaruan selesai diunduh. Ketuk tombol di bawah jika jendela pemasangan Android belum muncul.',
                  style: TextStyle(
                    fontSize: 12,
                    color: CapyColors.primaryForest,
                    height: 1.4,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              ClayButton(
                label: 'Instal Pembaruan',
                soundService: sfx,
                onPressed: controller.retryInstall,
              ),
            ] else ...[
              if (hasError) ...[
                ClayCard(
                  variant: ClaySurfaceVariant.alert,
                  padding: const EdgeInsets.all(12),
                  borderRadius: CapyRadii.input,
                  child: Text(
                    controller.errorMessage!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: CapyColors.alertText,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              ClayButton(
                label: hasError ? 'Coba Lagi' : 'Update Sekarang',
                soundService: sfx,
                onPressed: controller.startDownloadAndInstall,
              ),
              if (!isForce) ...[
                const SizedBox(height: 8),
                ClayButton(
                  label: 'Nanti Saja',
                  variant: ClayButtonVariant.secondary,
                  soundService: sfx,
                  onPressed: () {
                    controller.dismissOptionalUpdate();
                    Navigator.of(context).pop();
                  },
                ),
              ],
            ],
          ],
        );
      },
    );
  }
}
