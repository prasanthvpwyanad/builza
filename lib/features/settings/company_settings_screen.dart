import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core/session/session_scope.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/auth_errors.dart';
import '../../core/utils/pick_company_logo.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/company_logo.dart';
import 'user_privileges_screen.dart';

class CompanySettingsScreen extends StatefulWidget {
  const CompanySettingsScreen({super.key});

  @override
  State<CompanySettingsScreen> createState() => _CompanySettingsScreenState();
}

class _CompanySettingsScreenState extends State<CompanySettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  bool _nameReady = false;
  Uint8List? _pendingLogoBytes;
  String? _pendingLogoType;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final session = SessionScope.of(context);
    if (!_nameReady && session.company != null) {
      _name.text = session.company!.name;
      _nameReady = true;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool _hasChanges(String currentName, Uint8List? savedLogo) {
    final nameChanged = _name.text.trim() != currentName.trim();
    final logoChanged = _pendingLogoBytes != null && _pendingLogoBytes!.isNotEmpty;
    return nameChanged || logoChanged;
  }

  Future<void> _pickLogo() async {
    try {
      final logo = await pickCompanyLogo();
      if (logo == null || !mounted) return;
      setState(() {
        _pendingLogoBytes = logo.bytes;
        _pendingLogoType = logo.contentType;
      });
    } on AuthFailure catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final session = SessionScope.of(context);
    try {
      await session.updateCompany(
        name: _name.text,
        logoBytes: _pendingLogoBytes,
        logoContentType: _pendingLogoType,
      );
      if (!mounted) return;
      setState(() {
        _pendingLogoBytes = null;
        _pendingLogoType = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Company details saved.')),
      );
    } on AuthFailure catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final company = session.company;
    final me = session.user;
    if (company == null || me == null) {
      return const Scaffold(body: SizedBox.shrink());
    }

    final canManage = me.canManageUsers;
    final dirty = canManage && _hasChanges(company.name, company.logoBytes);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Company'),
        actions: [
          TextButton(
            onPressed: session.busy || !dirty ? null : _save,
            child: const Text('Save'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Company details', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  validator: validateCompanyName,
                  enabled: canManage && !session.busy,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(labelText: 'Company name'),
                ),
                const SizedBox(height: 12),
                CompanyLogoField(
                  name: _name.text,
                  bytes: _pendingLogoBytes ?? company.logoBytes,
                  enabled: canManage && !session.busy,
                  helper: _pendingLogoBytes != null
                      ? 'New logo selected. Tap Save to keep it.'
                      : company.hasLogo
                          ? 'Tap to choose a new logo, then Save.'
                          : 'Optional. PNG, JPG, or WEBP, up to 700 KB.',
                  onPick: _pickLogo,
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton.icon(
                    onPressed: session.busy || !dirty ? null : _save,
                    icon: session.busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.save_outlined),
                    label: Text(session.busy ? 'Saving…' : 'Save changes'),
                  ),
                ),
                if (dirty)
                  TextButton(
                    onPressed: session.busy
                        ? null
                        : () => setState(() {
                              _name.text = company.name;
                              _pendingLogoBytes = null;
                              _pendingLogoType = null;
                            }),
                    child: const Text('Discard changes'),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'This workspace is isolated. Administrators of other companies cannot see these records.',
            style: TextStyle(color: AppColors.muted, height: 1.4),
          ),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: const Icon(Icons.person_outline, color: AppColors.blue),
              title: Text(me.displayName, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${me.email}\n${me.roleLabel}'),
              isThreeLine: true,
            ),
          ),
          const SizedBox(height: 18),
          const Text('People', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          if (canManage) ...[
            FilledButton.icon(
              onPressed: session.busy ? null : () => showAddUserSheet(context),
              icon: const Icon(Icons.person_add_alt_1_outlined),
              label: const Text('Add user'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const UserPrivilegesScreen()),
                );
              },
              icon: const Icon(Icons.admin_panel_settings_outlined),
              label: const Text('User privileges'),
            ),
          ] else
            const Text(
              'An administrator sets privileges. Cashbook entries can be edited only by an admin or an accounts manager.',
              style: TextStyle(color: AppColors.muted, height: 1.4),
            ),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: () async {
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Sign out?'),
                  content: const Text('You will need your password to access this company again.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
                    FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sign out')),
                  ],
                ),
              );
              if (confirmed == true) {
                if (context.mounted) Navigator.of(context).pop();
                await session.signOut();
              }
            },
            icon: const Icon(Icons.logout),
            label: const Text('Sign out'),
          ),
        ],
      ),
    );
  }
}
