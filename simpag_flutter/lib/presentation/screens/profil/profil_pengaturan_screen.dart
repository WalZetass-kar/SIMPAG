import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_roles.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_formatter.dart';
import '../../providers/auth_provider.dart';
import '../../providers/core_providers.dart';

class ProfilPengaturanScreen extends ConsumerStatefulWidget {
  const ProfilPengaturanScreen({super.key});

  @override
  ConsumerState<ProfilPengaturanScreen> createState() =>
      _ProfilPengaturanScreenState();
}

class _ProfilPengaturanScreenState
    extends ConsumerState<ProfilPengaturanScreen> {
  bool _isBackingUp = false;

  Future<void> _runBackup() async {
    final user = ref.read(authControllerProvider).user;
    if (user == null || user.peran != UserRole.admin) return;
    setState(() => _isBackingUp = true);
    try {
      final result = await ref
          .read(backupServiceProvider)
          .createAndExportBackup(adminUid: user.idPengguna);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Backup ${result.recordCount} data selesai'
              '${result.uploadedToCloud ? ' & diunggah ke Firebase Storage' : ' (tersimpan lokal)'}.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal backup: $e')));
      }
    } finally {
      if (mounted) setState(() => _isBackingUp = false);
    }
  }

  Future<void> _handleLogout() async {
    try {
      await ref.read(authControllerProvider.notifier).logout();
    } on BusinessRuleException catch (e) {
      if (e.code == 'PENDING_SYNC' && mounted) {
        final force = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Data Belum Tersinkronisasi'),
            content: Text(
              '${e.message}\n\nJika keluar sekarang, pastikan Anda kembali login dengan koneksi internet agar antrean data lokal dapat dikirim ke server.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Batal'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppColors.error),
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Tetap Keluar'),
              ),
            ],
          ),
        );
        if (force == true) {
          await ref.read(authControllerProvider.notifier).logout(force: true);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).user;
    final syncState = ref.watch(syncStateProvider).valueOrNull;

    if (user == null) return const SizedBox.shrink();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: AppColors.maroon,
                  foregroundColor: AppColors.white,
                  child: Text(
                    user.namaPengguna.isNotEmpty
                        ? user.namaPengguna[0].toUpperCase()
                        : 'U',
                    style: const TextStyle(
                        fontSize: 22, fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.namaPengguna,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '${user.username} • ${user.email}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.maroonSoft,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          user.peran.label,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.maroon,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Status Sinkronisasi Offline-First',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const Divider(height: 20),
                _row('Koneksi',
                    (syncState?.isOnline ?? false) ? 'Online' : 'Offline'),
                _row('Antrean Belum Sinkron',
                    '${syncState?.pendingCount ?? 0} operasi'),
                _row(
                  'Sinkronisasi Terakhir',
                  syncState?.lastSyncedAt != null
                      ? DateFormatter.formatDateTime(syncState!.lastSyncedAt!)
                      : 'Belum pernah',
                ),
                if (syncState?.lastError != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Catatan: ${syncState!.lastError}',
                    style:
                        const TextStyle(fontSize: 12, color: AppColors.error),
                  ),
                ],
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: (syncState?.isOnline ?? false) &&
                            !(syncState?.isSyncing ?? false)
                        ? () => ref.read(syncEngineProvider).syncNow()
                        : null,
                    icon: const Icon(Icons.sync),
                    label: const Text('Sinkronkan Sekarang'),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.auto_awesome_outlined,
                    color: AppColors.maroon),
                title: const Text('Asisten AI Operasional SIMPAG'),
                subtitle: const Text(
                    'Tanya jawab strategi penjualan, stok, dan laporan'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.go('/ai-assistant'),
              ),
              if (user.peran == UserRole.admin) ...[
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.manage_accounts_outlined,
                      color: AppColors.maroon),
                  title: const Text('Manajemen Pengguna & Role'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.go('/pengguna'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.backup_outlined,
                      color: AppColors.maroon),
                  title: const Text('Pencadangan Basis Data (Backup JSON)'),
                  subtitle: const Text(
                      'Ekspor seluruh data lokal & unggah ke Firebase Storage'),
                  trailing: _isBackingUp
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.download_outlined),
                  onTap: _isBackingUp ? null : _runBackup,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: AppColors.error),
          onPressed: _handleLogout,
          icon: const Icon(Icons.logout),
          label: const Text('Keluar dari Akun'),
        ),
      ],
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: AppColors.textMuted)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
