import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/date_formatter.dart';
import '../providers/core_providers.dart';

class SyncStatusBadge extends ConsumerWidget {
  const SyncStatusBadge({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final syncAsync = ref.watch(syncStateProvider);

    return syncAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
      data: (state) {
        final Color bgColor;
        final Color fgColor;
        final IconData icon;
        final String label;

        if (state.isSyncing) {
          bgColor = AppColors.infoBg;
          fgColor = AppColors.info;
          icon = Icons.sync;
          label = 'Menyinkronkan...';
        } else if (!state.isOnline) {
          bgColor = AppColors.warningBg;
          fgColor = AppColors.warning;
          icon = Icons.cloud_off_outlined;
          label = state.pendingCount > 0
              ? 'Offline (${state.pendingCount} antrean)'
              : 'Mode Offline';
        } else if (state.pendingCount > 0) {
          bgColor = AppColors.warningBg;
          fgColor = AppColors.warning;
          icon = Icons.cloud_upload_outlined;
          label = '${state.pendingCount} belum sinkron';
        } else {
          bgColor = AppColors.successBg;
          fgColor = AppColors.success;
          icon = Icons.cloud_done_outlined;
          label = compact
              ? 'Tersinkron'
              : state.lastSyncedAt != null
                  ? 'Sinkron ${DateFormatter.formatTimeOnly(state.lastSyncedAt!)}'
                  : 'Online';
        }

        return InkWell(
          onTap: state.isOnline && !state.isSyncing
              ? () => ref.read(syncEngineProvider).syncNow()
              : null,
          borderRadius: BorderRadius.circular(999),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: fgColor.withValues(alpha: 0.25)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (state.isSyncing)
                  SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: fgColor,
                    ),
                  )
                else
                  Icon(icon, size: 15, color: fgColor),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: fgColor,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
