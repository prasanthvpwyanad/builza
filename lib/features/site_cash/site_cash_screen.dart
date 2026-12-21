import 'package:flutter/material.dart';

import '../../core/session/session_scope.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/auth_errors.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/result_alert.dart';
import '../../data/models/app_user.dart';
import '../../data/models/site_cash.dart';
import 'site_cash_sheets.dart';

class SiteCashScreen extends StatefulWidget {
  const SiteCashScreen({super.key});

  @override
  State<SiteCashScreen> createState() => _SiteCashScreenState();
}

class _SiteCashScreenState extends State<SiteCashScreen> {
  Future<List<AppUser>>? _users;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _users ??= SessionScope.maybeOf(context)?.loadUsers() ??
        Future.value(const <AppUser>[]);
  }

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.maybeOf(context);
    final user = session?.user;
    final canManage = user?.canManageSiteCash == true;
    final canSpend = user?.canRecordSiteExpense == true;
    return Scaffold(
      appBar: AppBar(title: const Text('Site cash')),
      body: session == null
          ? const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Sign in to keep site cash.',
                  style: TextStyle(color: AppColors.muted)),
            )
          : StreamBuilder<List<SiteCashBalance>>(
              stream: session.watchSiteCashBalances(),
              builder: (context, balanceSnap) {
                return StreamBuilder<List<SiteCashMove>>(
                  stream: session.watchSiteCashMoves(),
                  builder: (context, moveSnap) {
                    final balances =
                        balanceSnap.data ?? const <SiteCashBalance>[];
                    final moves = moveSnap.data ?? const <SiteCashMove>[];
                    final visibleBalances = user?.isSupervisor == true
                        ? balances
                            .where((item) => item.supervisorId == user!.uid)
                            .toList()
                        : balances;
                    final visibleMoves = user?.isSupervisor == true
                        ? moves
                            .where((item) => item.supervisorId == user!.uid)
                            .toList()
                        : moves;
                    final error = balanceSnap.error ?? moveSnap.error;
                    return ListView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                      children: [
                        const Text(
                          'Admin gives cash to a supervisor for site expenses. The remaining amount is the cash still with that supervisor.',
                          style:
                              TextStyle(color: AppColors.muted, height: 1.35),
                        ),
                        const SizedBox(height: 16),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Cash with supervisors',
                                    style: TextStyle(color: AppColors.muted)),
                                const SizedBox(height: 4),
                                Text(
                                  formatInr(totalSiteCash(visibleBalances)),
                                  style: const TextStyle(
                                      fontSize: 28,
                                      fontWeight: FontWeight.w800),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (canManage) ...[
                          FilledButton.icon(
                            onPressed: () async {
                              final users = await (_users ??
                                  Future.value(const <AppUser>[]));
                              if (!context.mounted) return;
                              await showGiveSiteCashSheet(
                                context,
                                supervisors: users
                                    .where((person) => person.isSupervisor)
                                    .toList(),
                              );
                            },
                            icon: const Icon(Icons.payments_outlined),
                            label: const Text('Give cash'),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: () => showReturnSiteCashSheet(context,
                                balances: balances),
                            icon: const Icon(Icons.undo),
                            label: const Text('Return cash'),
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (canSpend)
                          OutlinedButton.icon(
                            onPressed: () => showSiteCashExpenseSheet(
                              context,
                              balances: user?.isSupervisor == true
                                  ? visibleBalances
                                  : balances,
                            ),
                            icon: const Icon(Icons.receipt_long_outlined),
                            label: const Text('Add site expense'),
                          ),
                        if (error != null) ...[
                          const SizedBox(height: 12),
                          Text('Could not load site cash. $error',
                              style: const TextStyle(color: AppColors.red)),
                        ],
                        const SizedBox(height: 20),
                        const Text('Supervisors', style: AppType.card),
                        const SizedBox(height: 8),
                        if (visibleBalances.isEmpty)
                          const Text(
                            'No site cash given yet.',
                            style: TextStyle(color: AppColors.muted),
                          )
                        else
                          for (final item in visibleBalances)
                            Card(
                              child: ListTile(
                                title: Text(item.supervisorName,
                                    style: AppType.list),
                                subtitle:
                                    const Text('Cash still with supervisor'),
                                trailing: Text(
                                  formatInr(item.balance),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800),
                                ),
                              ),
                            ),
                        const SizedBox(height: 20),
                        const Text('History', style: AppType.card),
                        const SizedBox(height: 8),
                        if (visibleMoves.isEmpty)
                          const Text(
                            'No site cash entries yet.',
                            style: TextStyle(color: AppColors.muted),
                          )
                        else
                          for (final move in visibleMoves)
                            _MoveTile(
                              move: move,
                              canDelete: user?.isAdmin == true,
                            ),
                      ],
                    );
                  },
                );
              },
            ),
    );
  }
}

class _MoveTile extends StatelessWidget {
  const _MoveTile({required this.move, required this.canDelete});

  final SiteCashMove move;
  final bool canDelete;

  @override
  Widget build(BuildContext context) {
    final outgoing = !move.isGive;
    return Card(
      child: ListTile(
        onTap: canDelete ? () => _delete(context) : null,
        title: Text(move.title, style: AppType.list),
        subtitle: Text(
          [
            move.supervisorName,
            if (move.projectName.trim().isNotEmpty) move.projectName,
            if (move.category.trim().isNotEmpty) move.category,
            relativeDay(move.createdAt),
          ].join(' • '),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              formatSignedInr(move.amount, paid: outgoing),
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: outgoing ? AppColors.red : AppColors.green,
              ),
            ),
            if (canDelete) ...[
              const SizedBox(width: 6),
              const Icon(Icons.delete_outline,
                  size: 18, color: AppColors.muted),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _delete(BuildContext context) async {
    final session = SessionScope.maybeOf(context);
    if (session == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete site cash entry?'),
        content: Text(
            '${move.title} will be removed and the supervisor balance will be updated.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await session.deleteSiteCashMove(moveId: move.id);
      if (!context.mounted) return;
      await showSavedAlert(context, 'Site cash entry deleted.');
    } on AuthFailure catch (error) {
      if (!context.mounted) return;
      await showResultAlert(context, error.message);
    }
  }
}

void openSiteCash(BuildContext context) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => const SiteCashScreen()),
  );
}
