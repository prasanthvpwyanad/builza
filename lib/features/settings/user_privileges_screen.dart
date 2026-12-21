import 'package:flutter/material.dart';

import '../../core/session/session_scope.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/auth_errors.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/result_alert.dart';
import '../../data/models/app_user.dart';
import '../auth/widgets/auth_widgets.dart';

class UserPrivilegesScreen extends StatefulWidget {
  const UserPrivilegesScreen({super.key});

  @override
  State<UserPrivilegesScreen> createState() => _UserPrivilegesScreenState();
}

class _UserPrivilegesScreenState extends State<UserPrivilegesScreen> {
  Future<List<AppUser>>? _users;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _users ??= SessionScope.of(context).loadUsers();
  }

  void _reload() {
    setState(() => _users = SessionScope.of(context).loadUsers());
  }

  Future<void> _changeRole(AppUser person, String role) async {
    if (person.role == role) return;
    final session = SessionScope.of(context);
    try {
      await session.updateUserRole(uid: person.uid, role: role);
      if (!mounted) return;
      _reload();
    } on AuthFailure catch (error) {
      if (!mounted) return;
      await showResultAlert(context, error.message);
      _reload();
    }
  }

  Future<void> _addUser() async {
    final added = await showAddUserSheet(context);
    if (added) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final me = session.user;
    final canManage = me?.canManageUsers ?? false;
    return Scaffold(
      appBar: AppBar(title: const Text('User privileges')),
      floatingActionButton: canManage
          ? FloatingActionButton.extended(
              onPressed: session.busy ? null : _addUser,
              backgroundColor: AppColors.blue,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.person_add_alt_1_outlined),
              label: const Text('Add user'),
            )
          : null,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          const Text(
            'An administrator sets each person’s privilege. A supervisor can hold site cash and record site expenses. Cashbook entries can be edited only by an admin or an accounts manager.',
            style: TextStyle(color: AppColors.muted, height: 1.4),
          ),
          const SizedBox(height: 16),
          if (canManage) ...[
            FilledButton.icon(
              onPressed: session.busy ? null : _addUser,
              icon: const Icon(Icons.person_add_alt_1_outlined),
              label: const Text('Add user'),
            ),
            const SizedBox(height: 16),
          ],
          if (!canManage)
            const Text(
              'Only an administrator can change privileges.',
              style: TextStyle(color: AppColors.muted),
            )
          else
            FutureBuilder<List<AppUser>>(
              future: _users ?? Future.value(const <AppUser>[]),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const Padding(
                    padding: EdgeInsets.only(top: 32),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snapshot.hasError) {
                  return Text('Could not load users. ${snapshot.error}',
                      style: const TextStyle(color: AppColors.red));
                }
                final people = (snapshot.data ?? const <AppUser>[])
                    .where((person) => !person.isCustomer)
                    .toList();
                if (people.isEmpty) {
                  return const Text('No users yet.',
                      style: TextStyle(color: AppColors.muted));
                }
                return Column(
                  children: people
                      .map(
                        (person) => Card(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(person.displayName,
                                          style: AppType.list),
                                    ),
                                    if (person.uid == me?.uid)
                                      const Chip(
                                          label: Text('You'),
                                          visualDensity: VisualDensity.compact),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(person.email,
                                    style: const TextStyle(
                                        color: AppColors.muted)),
                                const SizedBox(height: 10),
                                DropdownButtonFormField<String>(
                                  key: ValueKey('${person.uid}:${person.role}'),
                                  initialValue:
                                      UserPrivileges.isKnown(person.role)
                                          ? person.role
                                          : UserPrivileges.member,
                                  decoration: const InputDecoration(
                                      labelText: 'Privilege'),
                                  items: UserPrivileges.values
                                      .map(
                                        (role) => DropdownMenuItem(
                                          value: role,
                                          child:
                                              Text(UserPrivileges.label(role)),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: session.busy
                                      ? null
                                      : (value) {
                                          if (value == null) return;
                                          _changeRole(person, value);
                                        },
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                      .toList(),
                );
              },
            ),
        ],
      ),
    );
  }
}

Future<bool> showAddUserSheet(BuildContext context) async {
  final added = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => const _AddUserSheet(),
  );
  return added == true;
}

class _AddUserSheet extends StatefulWidget {
  const _AddUserSheet();

  @override
  State<_AddUserSheet> createState() => _AddUserSheetState();
}

class _AddUserSheetState extends State<_AddUserSheet> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  String _role = UserPrivileges.member;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final session = SessionScope.of(context);
    setState(() => _saving = true);
    try {
      await session.addUser(
        name: _name.text,
        email: _email.text,
        password: _password.text,
        role: _role,
      );
      if (!mounted) return;
      final navigator = Navigator.of(context);
      final name = _name.text.trim();
      navigator.pop(true);
      await showSavedAlert(
          navigator.context, '$name can sign in with the password you set.');
    } on AuthFailure catch (error) {
      if (!mounted) return;
      await showResultAlert(context, error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 8, 20, MediaQuery.of(context).viewInsets.bottom + 24),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Add user', style: AppType.sheet),
              const SizedBox(height: 6),
              const Text(
                'They sign in with this email and password. You choose their privilege.',
                style: TextStyle(color: AppColors.muted, height: 1.35),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _name,
                enabled: !_saving,
                textCapitalization: TextCapitalization.words,
                validator: validatePersonName,
                decoration: const InputDecoration(labelText: 'Full name'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _email,
                enabled: !_saving,
                keyboardType: TextInputType.emailAddress,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                validator: validateEmail,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  hintText: 'yourname@example.com',
                ),
              ),
              const SizedBox(height: 12),
              PasswordField(
                controller: _password,
                validator: validatePassword,
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 12),
              PasswordField(
                controller: _confirm,
                label: 'Confirm password',
                validator: (value) =>
                    validateConfirmPassword(value, _password.text),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _role,
                decoration: const InputDecoration(labelText: 'Privilege'),
                items: UserPrivileges.values
                    .map((role) => DropdownMenuItem(
                        value: role, child: Text(UserPrivileges.label(role))))
                    .toList(),
                onChanged: _saving
                    ? null
                    : (value) => setState(() => _role = value ?? _role),
              ),
              const SizedBox(height: 8),
              const Text(
                'User can view the company. Supervisor can hold site cash and record site expenses. Accounts manager and Admin can edit cashbook entries and give site cash. Admin can add users and change privileges.',
                style: TextStyle(
                    color: AppColors.muted, fontSize: 12, height: 1.35),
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
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('Add user'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
