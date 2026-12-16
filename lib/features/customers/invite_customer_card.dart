import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/session/session_scope.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/auth_errors.dart';
import '../../core/utils/join_code.dart';
import '../../data/demo/sample_projects.dart';
import '../../data/models/app_user.dart';

class InviteCustomerCard extends StatefulWidget {
  const InviteCustomerCard({super.key, required this.project});

  final SampleProject project;

  @override
  State<InviteCustomerCard> createState() => _InviteCustomerCardState();
}

class _InviteCustomerCardState extends State<InviteCustomerCard> {
  Future<List<AppUser>>? _customers;
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _customers ??= SessionScope.maybeOf(context)?.loadUsers();
  }

  void _reload() {
    _customers = SessionScope.maybeOf(context)?.loadUsers();
  }

  Future<void> _invite() async {
    if (_busy) return;
    final session = SessionScope.of(context);
    setState(() => _busy = true);
    try {
      final code = await session.createCustomerInvite(widget.project);
      if (!mounted) return;
      final formatted = formatJoinCode(code);
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Referral code'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Give this code to the customer for ${widget.project.name}.'),
              const SizedBox(height: 12),
              SelectableText(formatted, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: 1.2, color: AppColors.blue)),
              const SizedBox(height: 8),
              const Text(
                'They choose Join as a customer on the sign-in screen. The code works once. After that, they sign in with their email and password.',
                style: TextStyle(color: AppColors.muted, height: 1.35),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: formatted));
                if (context.mounted) Navigator.pop(context);
              },
              child: const Text('Copy'),
            ),
            FilledButton(onPressed: () => Navigator.pop(context), child: const Text('OK')),
          ],
        ),
      );
      if (mounted) setState(_reload);
    } on AuthFailure catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(AppUser person) async {
    if (_busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove customer'),
        content: Text(
          'Remove ${person.displayName} from ${widget.project.name}? They can no longer open this site. Their email sign-in stays, but the project will not appear.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Remove')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final session = SessionScope.of(context);
    setState(() => _busy = true);
    try {
      await session.removeCustomer(projectId: widget.project.id, customerUid: person.uid);
      if (mounted) setState(_reload);
    } on AuthFailure catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Customers', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 4),
            const Text(
              'Invite a customer with a referral code. They sign in with their email until you remove them.',
              style: TextStyle(color: AppColors.muted, fontSize: 13, height: 1.35),
            ),
            const SizedBox(height: 12),
            FutureBuilder<List<AppUser>>(
              future: _customers,
              builder: (context, snapshot) {
                final people = (snapshot.data ?? const <AppUser>[])
                    .where((person) => person.isCustomer && person.projectIds.contains(widget.project.id))
                    .toList();
                if (people.isEmpty) {
                  return const Text('No customers on this project yet.', style: TextStyle(color: AppColors.muted));
                }
                return Column(
                  children: [
                    for (final person in people)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.person_outline, color: AppColors.blue),
                        title: Text(person.displayName, style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(person.email, style: const TextStyle(color: AppColors.muted)),
                        trailing: IconButton(
                          tooltip: 'Remove customer',
                          onPressed: _busy ? null : () => _remove(person),
                          icon: const Icon(Icons.person_remove_outlined, color: AppColors.red),
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _busy ? null : _invite,
              icon: _busy
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.qr_code_rounded),
              label: const Text('Invite customer'),
            ),
          ],
        ),
      ),
    );
  }
}
