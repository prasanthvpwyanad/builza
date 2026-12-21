import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../core/session/session_scope.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/auth_errors.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/result_alert.dart';
import '../../data/demo/sample_projects.dart';
import '../../data/models/app_user.dart';
import '../../data/models/cashbook_entry.dart';
import '../../data/models/site_cash.dart';

Future<void> showGiveSiteCashSheet(
  BuildContext context, {
  required List<AppUser> supervisors,
}) {
  return _showSheet(context, _GiveCashSheet(supervisors: supervisors));
}

Future<void> showReturnSiteCashSheet(
  BuildContext context, {
  required List<SiteCashBalance> balances,
}) {
  return _showSheet(context, _ReturnCashSheet(balances: balances));
}

Future<void> showSiteCashExpenseSheet(
  BuildContext context, {
  required List<SiteCashBalance> balances,
}) {
  return _showSheet(context, _ExpenseSheet(balances: balances));
}

Future<void> _showSheet(BuildContext context, Widget child) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => child,
  );
}

class _GiveCashSheet extends StatefulWidget {
  const _GiveCashSheet({required this.supervisors});

  final List<AppUser> supervisors;

  @override
  State<_GiveCashSheet> createState() => _GiveCashSheetState();
}

class _GiveCashSheetState extends State<_GiveCashSheet> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  String? _supervisorId;
  DateTime _date = _today();
  bool _saving = false;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final session = SessionScope.maybeOf(context);
    if (session == null) return;
    final supervisor = widget.supervisors
        .where((person) => person.uid == _supervisorId)
        .toList();
    if (supervisor.isEmpty) {
      await showResultAlert(context, 'Choose a supervisor.');
      return;
    }
    final amount = parseRupees(_amount.text);
    if (amount == null) return;
    setState(() => _saving = true);
    try {
      await session.giveSiteCash(
        supervisorId: supervisor.first.uid,
        supervisorName: supervisor.first.displayName,
        amount: amount,
        description: _note.text,
        date: _date,
      );
      if (!mounted) return;
      final navigator = Navigator.of(context);
      navigator.pop();
      await showSavedAlert(
          navigator.context, 'Cash given to ${supervisor.first.displayName}.');
    } on AuthFailure catch (error) {
      if (!mounted) return;
      await showResultAlert(context, error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _SheetPad(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Give site cash', style: AppType.sheet),
            const SizedBox(height: 6),
            const Text(
              'This cash stays with the supervisor until it is spent or returned.',
              style: TextStyle(color: AppColors.muted, height: 1.35),
            ),
            const SizedBox(height: 16),
            if (widget.supervisors.isEmpty)
              const Text(
                'Add a supervisor in User privileges first.',
                style: TextStyle(color: AppColors.muted),
              )
            else
              DropdownButtonFormField<String>(
                initialValue: _supervisorId,
                decoration: const InputDecoration(labelText: 'Supervisor'),
                items: [
                  for (final person in widget.supervisors)
                    DropdownMenuItem(
                        value: person.uid, child: Text(person.displayName)),
                ],
                onChanged: _saving
                    ? null
                    : (value) => setState(() => _supervisorId = value),
                validator: (value) =>
                    value == null ? 'Choose a supervisor.' : null,
              ),
            const SizedBox(height: 12),
            _AmountField(controller: _amount, enabled: !_saving),
            const SizedBox(height: 12),
            _DateField(
                date: _date,
                enabled: !_saving,
                onChanged: (value) => setState(() => _date = value)),
            const SizedBox(height: 12),
            TextFormField(
              controller: _note,
              enabled: !_saving,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Note (optional)'),
            ),
            const SizedBox(height: 16),
            _SaveButton(
                saving: _saving,
                label: 'Give cash',
                onPressed: widget.supervisors.isEmpty ? null : _save),
          ],
        ),
      ),
    );
  }
}

class _ReturnCashSheet extends StatefulWidget {
  const _ReturnCashSheet({required this.balances});

  final List<SiteCashBalance> balances;

  @override
  State<_ReturnCashSheet> createState() => _ReturnCashSheetState();
}

class _ReturnCashSheetState extends State<_ReturnCashSheet> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  String? _supervisorId;
  DateTime _date = _today();
  bool _saving = false;

  List<SiteCashBalance> get _withCash =>
      widget.balances.where((item) => item.balance > 0).toList();

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final session = SessionScope.maybeOf(context);
    if (session == null) return;
    final match =
        _withCash.where((item) => item.supervisorId == _supervisorId).toList();
    if (match.isEmpty) {
      await showResultAlert(context, 'Choose a supervisor.');
      return;
    }
    final amount = parseRupees(_amount.text);
    if (amount == null) return;
    setState(() => _saving = true);
    try {
      await session.returnSiteCash(
        supervisorId: match.first.supervisorId,
        supervisorName: match.first.supervisorName,
        amount: amount,
        description: _note.text,
        date: _date,
      );
      if (!mounted) return;
      final navigator = Navigator.of(context);
      navigator.pop();
      await showSavedAlert(navigator.context, 'Returned cash saved.');
    } on AuthFailure catch (error) {
      if (!mounted) return;
      await showResultAlert(context, error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _SheetPad(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Return site cash', style: AppType.sheet),
            const SizedBox(height: 16),
            if (_withCash.isEmpty)
              const Text(
                'No supervisor is holding site cash.',
                style: TextStyle(color: AppColors.muted),
              )
            else
              DropdownButtonFormField<String>(
                initialValue: _supervisorId,
                decoration: const InputDecoration(labelText: 'Supervisor'),
                items: [
                  for (final item in _withCash)
                    DropdownMenuItem(
                      value: item.supervisorId,
                      child: Text(
                          '${item.supervisorName} · ${formatInr(item.balance)}'),
                    ),
                ],
                onChanged: _saving
                    ? null
                    : (value) => setState(() => _supervisorId = value),
                validator: (value) =>
                    value == null ? 'Choose a supervisor.' : null,
              ),
            const SizedBox(height: 12),
            _AmountField(controller: _amount, enabled: !_saving),
            const SizedBox(height: 12),
            _DateField(
                date: _date,
                enabled: !_saving,
                onChanged: (value) => setState(() => _date = value)),
            const SizedBox(height: 12),
            TextFormField(
              controller: _note,
              enabled: !_saving,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Note (optional)'),
            ),
            const SizedBox(height: 16),
            _SaveButton(
                saving: _saving,
                label: 'Save return',
                onPressed: _withCash.isEmpty ? null : _save),
          ],
        ),
      ),
    );
  }
}

class _ExpenseSheet extends StatefulWidget {
  const _ExpenseSheet({required this.balances});

  final List<SiteCashBalance> balances;

  @override
  State<_ExpenseSheet> createState() => _ExpenseSheetState();
}

class _ExpenseSheetState extends State<_ExpenseSheet> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _description = TextEditingController();
  final _labourer = TextEditingController();
  final _vendor = TextEditingController();
  String? _supervisorId;
  String? _projectId;
  String _category = 'Material';
  DateTime _date = _today();
  bool _saving = false;

  static const _categories = ['Material', 'Labour', 'Transport', 'Other'];

  List<SiteCashBalance> get _withCash =>
      widget.balances.where((item) => item.balance > 0).toList();

  bool get _needsVendor =>
      cashbookNeedsVendor(received: false, category: _category);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final user = SessionScope.maybeOf(context)?.user;
    if (user?.isSupervisor == true) {
      _supervisorId = user!.uid;
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _description.dispose();
    _labourer.dispose();
    _vendor.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final session = SessionScope.maybeOf(context);
    if (session == null) return;
    final match = widget.balances
        .where((item) => item.supervisorId == _supervisorId)
        .toList();
    if (match.isEmpty) {
      await showResultAlert(context, 'Choose a supervisor.');
      return;
    }
    final project =
        activeProjects.value.where((item) => item.id == _projectId).toList();
    if (project.isEmpty) {
      await showResultAlert(context, 'Select a project.');
      return;
    }
    final amount = parseRupees(_amount.text);
    if (amount == null) return;
    setState(() => _saving = true);
    try {
      await session.addSiteCashExpense(
        supervisorId: match.first.supervisorId,
        supervisorName: match.first.supervisorName,
        amount: amount,
        projectId: project.first.id,
        projectName: project.first.name,
        category: _category,
        description: _description.text,
        labourerName: _labourer.text,
        vendorName: _vendor.text,
        date: _date,
      );
      if (!mounted) return;
      final navigator = Navigator.of(context);
      navigator.pop();
      await showSavedAlert(navigator.context, 'Site expense saved.');
    } on AuthFailure catch (error) {
      if (!mounted) return;
      await showResultAlert(context, error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = SessionScope.maybeOf(context)?.user;
    final lockSupervisor = user?.isSupervisor == true;
    return _SheetPad(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Site expense', style: AppType.sheet),
            const SizedBox(height: 6),
            const Text(
              'This expense is paid from the supervisor’s site cash and saved in Cashbook.',
              style: TextStyle(color: AppColors.muted, height: 1.35),
            ),
            const SizedBox(height: 16),
            if (_withCash.isEmpty && !lockSupervisor)
              const Text(
                'Give site cash to a supervisor first.',
                style: TextStyle(color: AppColors.muted),
              )
            else if (!lockSupervisor)
              DropdownButtonFormField<String>(
                initialValue: _supervisorId,
                decoration: const InputDecoration(labelText: 'Supervisor'),
                items: [
                  for (final item in _withCash)
                    DropdownMenuItem(
                      value: item.supervisorId,
                      child: Text(
                          '${item.supervisorName} · ${formatInr(item.balance)}'),
                    ),
                ],
                onChanged: _saving
                    ? null
                    : (value) => setState(() => _supervisorId = value),
                validator: (value) =>
                    value == null ? 'Choose a supervisor.' : null,
              )
            else
              Text(
                'Paying from your site cash.',
                style: TextStyle(color: AppColors.muted),
              ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _projectId,
              decoration: const InputDecoration(labelText: 'Project'),
              items: [
                for (final project in activeProjects.value)
                  DropdownMenuItem(
                      value: project.id, child: Text(project.name)),
              ],
              onChanged: _saving
                  ? null
                  : (value) => setState(() => _projectId = value),
              validator: (value) => value == null ? 'Select a project.' : null,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: const InputDecoration(labelText: 'Category'),
              items: [
                for (final category in _categories)
                  DropdownMenuItem(value: category, child: Text(category)),
              ],
              onChanged: _saving
                  ? null
                  : (value) => setState(() => _category = value ?? _category),
            ),
            const SizedBox(height: 12),
            _AmountField(controller: _amount, enabled: !_saving),
            const SizedBox(height: 12),
            if (_category == 'Labour') ...[
              TextFormField(
                controller: _labourer,
                enabled: !_saving,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Labourer name'),
                validator: (value) => (value == null || value.trim().length < 2)
                    ? 'Enter the labourer name'
                    : null,
              ),
              const SizedBox(height: 12),
            ],
            if (_needsVendor) ...[
              TextFormField(
                controller: _vendor,
                enabled: !_saving,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Vendor name'),
                validator: (value) => (value == null || value.trim().length < 2)
                    ? 'Enter the vendor name'
                    : null,
              ),
              const SizedBox(height: 12),
            ],
            _DateField(
                date: _date,
                enabled: !_saving,
                onChanged: (value) => setState(() => _date = value)),
            const SizedBox(height: 12),
            TextFormField(
              controller: _description,
              enabled: !_saving,
              textCapitalization: TextCapitalization.sentences,
              decoration:
                  const InputDecoration(labelText: 'Description (optional)'),
            ),
            const SizedBox(height: 16),
            _SaveButton(
              saving: _saving,
              label: 'Save expense',
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetPad extends StatelessWidget {
  const _SheetPad({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 8, 20, MediaQuery.of(context).viewInsets.bottom + 24),
      child: SingleChildScrollView(child: child),
    );
  }
}

class _AmountField extends StatelessWidget {
  const _AmountField({required this.controller, required this.enabled});

  final TextEditingController controller;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      enabled: enabled,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9,.]'))],
      validator: (value) =>
          parseRupees(value) == null ? 'Enter a valid amount.' : null,
      decoration:
          const InputDecoration(labelText: 'Amount (₹)', prefixText: '₹ '),
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({
    required this.date,
    required this.enabled,
    required this.onChanged,
  });

  final DateTime date;
  final bool enabled;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: !enabled
          ? null
          : () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: date,
                firstDate: DateTime(2020),
                lastDate: DateTime(DateTime.now().year + 2),
              );
              if (picked == null) return;
              onChanged(DateTime(picked.year, picked.month, picked.day));
            },
      child: InputDecorator(
        decoration: const InputDecoration(
          labelText: 'Date',
          suffixIcon: Icon(Icons.calendar_today_outlined),
        ),
        child: Text(DateFormat('d MMM yyyy').format(date)),
      ),
    );
  }
}

class _SaveButton extends StatelessWidget {
  const _SaveButton({
    required this.saving,
    required this.label,
    required this.onPressed,
  });

  final bool saving;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: saving ? null : onPressed,
        child: Text(saving ? 'Saving...' : label),
      ),
    );
  }
}

DateTime _today() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}
