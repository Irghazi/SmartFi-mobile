import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/support_config.dart';
import '../../../core/services/audio_service.dart';
import '../../../core/services/bug_report_service.dart';
import '../../../core/theme/neo_colors.dart';
import '../../../shared/widgets/neo_button.dart';
import '../../../shared/widgets/neo_card.dart';
import '../../../shared/widgets/neo_input.dart';
import '../../auth/providers/auth_provider.dart';
import '../../update/providers/app_update_provider.dart';

/// Kartu form kirim Bug Report / Saran Fitur langsung dari dalam aplikasi
class BugReportCard extends ConsumerStatefulWidget {
  const BugReportCard({super.key});

  @override
  ConsumerState<BugReportCard> createState() => _BugReportCardState();
}

class _BugReportCardState extends ConsumerState<BugReportCard> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  late final TextEditingController _emailController;

  String _category = 'bug';
  bool _isSending = false;

  @override
  void initState() {
    super.initState();
    final userEmail = ref.read(authStateProvider).valueOrNull?.email ?? '';
    _emailController = TextEditingController(text: userEmail);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  String get _platformLabel {
    if (kIsWeb) return 'Web';
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'Android';
      case TargetPlatform.iOS:
        return 'iOS';
      case TargetPlatform.linux:
        return 'Linux';
      case TargetPlatform.windows:
        return 'Windows';
      case TargetPlatform.macOS:
        return 'macOS';
      case TargetPlatform.fuchsia:
        return 'Fuchsia';
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final user = ref.read(authStateProvider).valueOrNull;
    final versionInfo = ref.read(appUpdateProvider).currentVersion;

    setState(() => _isSending = true);
    try {
      final result = await BugReportService().submitReport(
        BugReportPayload(
          category: _category,
          title: _titleController.text.trim(),
          description: _descController.text.trim(),
          reporterEmail: _emailController.text.trim(),
          reporterName: user?.name ?? 'Pengguna SmartFi',
          userId: user?.id ?? 'guest',
          appVersion: versionInfo.versionName,
          buildNumber: versionInfo.buildNumber,
          platform: _platformLabel,
        ),
      );

      if (!mounted) return;
      _titleController.clear();
      _descController.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.message),
          backgroundColor: NeoColors.successGreen,
        ),
      );
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            backgroundColor: NeoColors.dangerRed,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textCol = NeoColors.text(context);
    final mutedCol = NeoColors.mutedText(context);
    final borderCol = NeoColors.border(context);
    final secondaryCol = NeoColors.surfaceSecondary(context);
    final versionInfo = ref.watch(appUpdateProvider).currentVersion;

    return NeoCard(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: NeoColors.dangerRedLight,
                    border: Border.all(color: NeoColors.black, width: 2),
                    boxShadow: NeoColors.hardShadow(offset: 2),
                  ),
                  child: const Icon(
                    Icons.bug_report_outlined,
                    color: NeoColors.black,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'LAPOR BUG & SARAN',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.5,
                        ),
                      ),
                      Text(
                        'TUJUAN: ${SupportConfig.supportEmail.toUpperCase()}',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          color: mutedCol,
                          letterSpacing: 0.3,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              'KATEGORI LAPORAN',
              style: TextStyle(
                color: textCol,
                fontWeight: FontWeight.w900,
                fontSize: 11,
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                _buildCategoryChip(
                  context: context,
                  value: 'bug',
                  label: 'BUG',
                ),
                const SizedBox(width: 6),
                _buildCategoryChip(
                  context: context,
                  value: 'suggestion',
                  label: 'SARAN',
                ),
                const SizedBox(width: 6),
                _buildCategoryChip(
                  context: context,
                  value: 'other',
                  label: 'LAINNYA',
                ),
              ],
            ),
            const SizedBox(height: 12),
            NeoInput(
              label: 'Judul Singkat',
              hintText: 'Contoh: Tombol export tidak merespon',
              controller: _titleController,
              validator: (val) {
                if (val == null || val.trim().isEmpty) {
                  return 'Judul laporan wajib diisi';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            NeoInput(
              label: 'Detail Masalah / Masukan',
              hintText: 'Jelaskan langkah kejadian atau saran fitur Anda...',
              controller: _descController,
              maxLines: 4,
              validator: (val) {
                if (val == null || val.trim().length < 10) {
                  return 'Tuliskan penjelasan minimal 10 karakter';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            NeoInput(
              label: 'Email Balasan (Opsional)',
              hintText: 'email@anda.com',
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: secondaryCol,
                border: Border.all(color: borderCol, width: 1.5),
              ),
              child: Text(
                'Info otomatis terlampir: ${versionInfo.displayLabel} • $_platformLabel',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: mutedCol,
                ),
              ),
            ),
            const SizedBox(height: 16),
            NeoButton(
              text: 'KIRIM LAPORAN',
              variant: NeoButtonVariant.primary,
              isLoading: _isSending,
              icon: const Icon(Icons.send, size: 16, color: NeoColors.white),
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryChip({
    required BuildContext context,
    required String value,
    required String label,
  }) {
    final selected = _category == value;
    return Expanded(
      child: InkWell(
        onTap: () {
          AudioService().playClickSound();
          setState(() => _category = value);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: selected
                ? NeoColors.yellowAccent
                : NeoColors.surfaceSecondary(context),
            border: Border.all(
              color: selected ? NeoColors.black : NeoColors.border(context),
              width: selected ? 2.5 : 1.5,
            ),
            boxShadow: selected ? NeoColors.hardShadow(offset: 2) : const [],
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 11,
              color: selected ? NeoColors.black : NeoColors.text(context),
            ),
          ),
        ),
      ),
    );
  }
}
