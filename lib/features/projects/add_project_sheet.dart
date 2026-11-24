import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../core/session/session_scope.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/auth_errors.dart';
import '../../core/utils/money.dart';
import '../../data/demo/sample_projects.dart';

Future<void> showAddProjectSheet(BuildContext context) {
  final user = SessionScope.maybeOf(context)?.user;
  if (user == null || !user.canManageProjects) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Only an admin or accounts manager can add projects.')),
    );
    return Future.value();
  }
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => const AddProjectSheet(),
  );
}

class AddProjectSheet extends StatefulWidget {
  const AddProjectSheet({super.key});

  @override
  State<AddProjectSheet> createState() => _AddProjectSheetState();
}

class _AddProjectSheetState extends State<AddProjectSheet> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _client = TextEditingController();
  final _phone = TextEditingController();
  final _location = TextEditingController();
  final _agreement = TextEditingController();
  final _notes = TextEditingController();
  String _status = 'In progress';
  DateTime _startedOn = DateTime.now();
  bool _saving = false;

  static const _statuses = ['In progress', 'On hold', 'Completed'];

  @override
  void dispose() {
    _name.dispose();
    _client.dispose();
    _phone.dispose();
    _location.dispose();
    _agreement.dispose();
    _notes.dispose();
    super.dispose();
  }

  int? _agreementAmount() {
    final raw = _agreement.text.trim();
    if (raw.isEmpty) return 0;
    final cleaned = raw.replaceAll(',', '').replaceAll('₹', '');
    final value = double.tryParse(cleaned);
    if (value == null || value < 0) return null;
    return value.round();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startedOn,
      firstDate: DateTime(2020),
      lastDate: DateTime(DateTime.now().year + 5),
    );
    if (picked == null) return;
    setState(() => _startedOn = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final user = SessionScope.maybeOf(context)?.user;
    if (user == null || !user.canManageProjects) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Only an admin or accounts manager can add projects.')),
      );
      return;
    }
    final agreement = _agreementAmount();
    if (agreement == null) return;
    final name = _name.text.trim();
    setState(() => _saving = true);
    final project = SampleProject(
      id: _projectId(name),
      name: name,
      client: _client.text.trim(),
      clientPhone: _phone.text.trim().isEmpty ? '—' : _phone.text.trim(),
      location: _location.text.trim().isEmpty ? '—' : _location.text.trim(),
      status: _status,
      startedOn: DateFormat('d MMM yyyy').format(_startedOn),
      agreement: formatInr(agreement),
      received: formatInr(0),
      paid: formatInr(0),
      balance: formatInr(0),
      notes: _notes.text.trim(),
      entries: const [],
      dues: const [],
    );
    addProject(project);
    final session = SessionScope.maybeOf(context);
    try {
      if (session != null && session.isAuthenticated) {
        await session.saveProject(project);
      }
    } on AuthFailure catch (error) {
      deleteProject(project.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
      setState(() => _saving = false);
      return;
    }
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    messenger.showSnackBar(SnackBar(content: Text('$name added.')));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 8, 20, MediaQuery.of(context).viewInsets.bottom + 24),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Add project', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
              const SizedBox(height: 16),
              TextFormField(
                controller: _name,
                enabled: !_saving,
                textCapitalization: TextCapitalization.characters,
                validator: (value) {
                  final text = value?.trim() ?? '';
                  if (text.length < 2) return 'Enter the project name.';
                  return null;
                },
                decoration: const InputDecoration(labelText: 'Project name'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _client,
                enabled: !_saving,
                textCapitalization: TextCapitalization.words,
                validator: (value) {
                  final text = value?.trim() ?? '';
                  if (text.length < 2) return 'Enter the client name.';
                  return null;
                },
                decoration: const InputDecoration(labelText: 'Client name'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phone,
                enabled: !_saving,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Client phone'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _location,
                enabled: !_saving,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Location'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _status,
                decoration: const InputDecoration(labelText: 'Status'),
                items: _statuses.map((status) => DropdownMenuItem(value: status, child: Text(status))).toList(),
                onChanged: _saving ? null : (value) => setState(() => _status = value ?? _status),
              ),
              const SizedBox(height: 12),
              InkWell(
                onTap: _saving ? null : _pickDate,
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'Started on'),
                  child: Text(DateFormat('d MMM yyyy').format(_startedOn)),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _agreement,
                enabled: !_saving,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9,.]'))],
                validator: (value) {
                  if ((value ?? '').trim().isEmpty) return null;
                  return _agreementAmount() == null ? 'Enter a valid agreement amount.' : null;
                },
                decoration: const InputDecoration(labelText: 'Agreement value (₹)', prefixText: '₹ '),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _notes,
                enabled: !_saving,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Notes'),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('Save project'),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Saved for this company. It stays in the project list after you reinstall the app.',
                style: TextStyle(color: AppColors.muted, fontSize: 12, height: 1.35),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _projectId(String name) {
  final slug = name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-+|-+$'), '');
  final base = slug.isEmpty ? 'project' : slug;
  return '$base-${DateTime.now().millisecondsSinceEpoch}';
}
