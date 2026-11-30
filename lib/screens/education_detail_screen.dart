import 'package:material_ui/material_ui.dart';
import 'package:myportofolio_mobile/models/education.dart';
import 'package:myportofolio_mobile/services/api_client.dart';
import 'package:myportofolio_mobile/services/auth_state.dart';
import 'package:myportofolio_mobile/widgets/auth_guard.dart';
import 'package:provider/provider.dart';

/// Shows every field of one education entry.
///
/// Logged-in users also get a delete action (`DELETE /api/v1/education/<id>/`).
/// The screen pops with `true` after a successful delete so the list refreshes.
class EducationDetailScreen extends StatefulWidget {
  const EducationDetailScreen({required this.education, super.key});

  final Education education;

  @override
  State<EducationDetailScreen> createState() => _EducationDetailScreenState();
}

class _EducationDetailScreenState extends State<EducationDetailScreen> {
  bool _isDeleting = false;

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<bool> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus edukasi?'),
        content: Text(
          '${widget.education.program} di ${widget.education.institution} '
          'akan dihapus permanen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  Future<void> _delete() async {
    final id = widget.education.id;
    if (id == null || !await _confirmDelete() || !mounted) return;
    if (!await ensureLoggedIn(context) || !mounted) return;
    final token = context.read<AuthState>().token;
    if (token == null) return;

    setState(() => _isDeleting = true);
    Object? error;
    try {
      await context.read<ApiClient>().deleteEducation(id, token: token);
    } on Exception catch (e) {
      error = e;
    }
    if (!mounted) return;
    setState(() => _isDeleting = false);

    if (error == null) {
      _showSnackBar('Edukasi berhasil dihapus.');
      Navigator.pop(context, true);
    } else if (error is ApiException && error.statusCode == 401) {
      await context.read<AuthState>().logout();
      if (!mounted) return;
      _showSnackBar('Sesi berakhir, silakan login kembali.');
      await ensureLoggedIn(context);
    } else if (error is ApiException && error.statusCode == 403) {
      _showSnackBar('Akun ini tidak punya izin menghapus edukasi (HTTP 403).');
    } else if (error is ApiException) {
      _showSnackBar('Gagal menghapus edukasi (HTTP ${error.statusCode}).');
    } else {
      _showSnackBar('Tidak dapat terhubung ke server.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final education = widget.education;
    final isLoggedIn = context.watch<AuthState>().isLoggedIn;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Edukasi'),
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
        actions: [
          if (isLoggedIn)
            IconButton(
              tooltip: 'Hapus',
              onPressed: _isDeleting ? null : _delete,
              icon: _isDeleting
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.delete_outline),
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              education.program,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 16),
            _DetailSection(label: 'Institusi', value: education.institution),
            _DetailSection(label: 'Program Studi', value: education.program),
            _DetailSection(
              label: 'Tahun Mulai',
              value: '${education.startYear}',
            ),
            _DetailSection(
              label: 'Tahun Selesai',
              value: '${education.endYear}',
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailSection extends StatelessWidget {
  const _DetailSection({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          SelectableText(value),
        ],
      ),
    );
  }
}
