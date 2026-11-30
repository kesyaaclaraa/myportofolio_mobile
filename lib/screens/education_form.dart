import 'package:material_ui/material_ui.dart';
import 'package:myportofolio_mobile/models/education.dart';
import 'package:myportofolio_mobile/screens/education_list_screen.dart';
import 'package:myportofolio_mobile/services/api_client.dart';
import 'package:myportofolio_mobile/services/auth_state.dart';
import 'package:myportofolio_mobile/widgets/auth_guard.dart';
import 'package:myportofolio_mobile/widgets/left_drawer.dart';
import 'package:provider/provider.dart';

/// Form that POSTs a new education entry to `/api/v1/education/`.
///
/// When [popOnSuccess] is true (opened from [EducationListScreen]), "Lihat
/// Daftar" pops back with `true` so the existing list refreshes. Otherwise it
/// replaces this page with a freshly loaded list.
class EducationFormPage extends StatefulWidget {
  const EducationFormPage({this.popOnSuccess = false, super.key});

  final bool popOnSuccess;

  @override
  State<EducationFormPage> createState() => _EducationFormPageState();
}

class _EducationFormPageState extends State<EducationFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _institution = TextEditingController();
  final _program = TextEditingController();
  final _startYear = TextEditingController();
  final _endYear = TextEditingController();
  bool _isSubmitting = false;

  @override
  void dispose() {
    _institution.dispose();
    _program.dispose();
    _startYear.dispose();
    _endYear.dispose();
    super.dispose();
  }

  String? _validateName(String? value, String label) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return '$label tidak boleh kosong!';
    if (text.length > 100) return '$label maksimal 100 karakter!';
    return null;
  }

  String? _validateYear(String? value, {bool isEnd = false}) {
    final label = isEnd ? 'Tahun selesai' : 'Tahun mulai';
    final text = value?.trim() ?? '';
    if (text.isEmpty) return '$label tidak boleh kosong!';
    final year = int.tryParse(text);
    if (!RegExp(r'^\d{4}$').hasMatch(text) || year == null) {
      return '$label harus berupa 4 digit angka!';
    }
    if (year < 1900 || year > DateTime.now().year) {
      return '$label harus antara 1900 dan ${DateTime.now().year}!';
    }
    final start = int.tryParse(_startYear.text.trim());
    if (isEnd && start != null && year < start) {
      return 'Tahun selesai tidak boleh sebelum tahun mulai!';
    }
    return null;
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String _errorMessage(ApiException e) {
    switch (e.statusCode) {
      case 400:
        return 'Data edukasi tidak valid (HTTP 400).';
      case 403:
        return 'Akun ini tidak punya izin menambah edukasi (HTTP 403).';
      default:
        return 'Gagal menyimpan edukasi (HTTP ${e.statusCode}).';
    }
  }

  void _resetForm() {
    _formKey.currentState!.reset();
    for (final controller in [_institution, _program, _startYear, _endYear]) {
      controller.clear();
    }
  }

  Future<void> _saveEducation() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();

    if (!await ensureLoggedIn(context) || !mounted) return;
    final token = context.read<AuthState>().token;
    if (token == null) return;

    final newEducation = Education(
      institution: _institution.text.trim(),
      program: _program.text.trim(),
      startYear: int.parse(_startYear.text.trim()),
      endYear: int.parse(_endYear.text.trim()),
    );

    setState(() => _isSubmitting = true);
    Education? created;
    Object? error;
    try {
      created = await context.read<ApiClient>().createEducation(
        newEducation,
        token: token,
      );
    } on Exception catch (e) {
      error = e;
    }
    if (!mounted) return;
    // Stop the spinner before showing a dialog or pushing the login screen.
    setState(() => _isSubmitting = false);

    if (created != null) {
      _resetForm();
      await _showCreatedDialog(created);
    } else if (error is ApiException && error.statusCode == 401) {
      // Token expired or revoked: clear it and ask the user to log in again.
      await context.read<AuthState>().logout();
      if (!mounted) return;
      _showSnackBar('Sesi berakhir, silakan login kembali.');
      await ensureLoggedIn(context);
    } else if (error is ApiException) {
      _showSnackBar(_errorMessage(error));
    } else {
      _showSnackBar('Tidak dapat terhubung ke server.');
    }
  }

  Future<void> _showCreatedDialog(Education created) async {
    final openList = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edukasi berhasil ditambahkan!'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Institusi: ${created.institution}'),
              Text('Program Studi: ${created.program}'),
              Text('Tahun Mulai: ${created.startYear}'),
              Text('Tahun Selesai: ${created.endYear}'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Tambah Lagi'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Lihat Daftar'),
          ),
        ],
      ),
    );
    if (openList != true || !mounted) return;
    if (widget.popOnSuccess) {
      Navigator.pop(context, true);
    } else {
      await Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const EducationListScreen()),
      );
    }
  }

  Widget _field({
    required String label,
    required TextEditingController controller,
    required FormFieldValidator<String> validator,
    bool isYear = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        decoration: InputDecoration(
          labelText: label,
          hintText: isYear ? 'Contoh: 2025' : label,
          border: const OutlineInputBorder(),
          errorMaxLines: 3,
        ),
        keyboardType: isYear ? TextInputType.number : TextInputType.text,
        textInputAction: TextInputAction.next,
        validator: validator,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tambah Edukasi'),
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
      ),
      drawer: const LeftDrawer(),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Riwayat pendidikan yang telah diselesaikan',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Semua kolom wajib diisi. Nama institusi dan program studi '
                'maksimal 100 karakter. Tahun harus antara 1900 dan tahun ini.',
              ),
              const SizedBox(height: 24),
              _field(
                label: 'Nama Institusi',
                controller: _institution,
                validator: (value) => _validateName(value, 'Nama institusi'),
              ),
              _field(
                label: 'Program Studi',
                controller: _program,
                validator: (value) => _validateName(value, 'Program studi'),
              ),
              _field(
                label: 'Tahun Mulai',
                controller: _startYear,
                isYear: true,
                validator: (value) => _validateYear(value),
              ),
              _field(
                label: 'Tahun Selesai',
                controller: _endYear,
                isYear: true,
                validator: (value) => _validateYear(value, isEnd: true),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  foregroundColor: Colors.white,
                ),
                onPressed: _isSubmitting ? null : _saveEducation,
                child: _isSubmitting
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Simpan'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
