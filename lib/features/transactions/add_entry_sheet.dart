import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../core/session/session_scope.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/auth_errors.dart';
import '../../core/utils/money.dart';
import '../../core/utils/pick_material_bill.dart';
import '../../core/utils/pick_project_document.dart';
import '../../data/demo/sample_projects.dart';
import '../../data/models/cashbook_entry.dart';
import '../projects/file_view_screen.dart';

void openCashbookEntryForEdit(BuildContext context, CashbookEntry entry) {
  final user = SessionScope.maybeOf(context)?.user;
  if (user != null && user.canEditCashbook) {
    showCashbookEntrySheet(context, entry: entry);
    return;
  }
  if (entry.hasBill) {
    openCashbookBill(context, entry);
    return;
  }
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(content: Text('Only an admin or accounts manager can edit cashbook entries.')),
  );
}

Future<void> openCashbookBill(BuildContext context, CashbookEntry entry) async {
  final session = SessionScope.maybeOf(context);
  if (session == null || !session.isAuthenticated) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sign in to open the bill.')));
    return;
  }
  try {
    final bytes = await session.loadCashbookBill(entryId: entry.id);
    if (!context.mounted) return;
    await openFileView(
      context,
      index: 0,
      files: [
        ViewableFile(
          title: entry.billFileName,
          bytes: bytes,
          contentType: entry.billContentType,
          subtitle: formatFileSize(entry.billSizeBytes),
        ),
      ],
    );
  } on AuthFailure catch (error) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
  }
}

Future<void> showCashbookEntrySheet(BuildContext context, {CashbookEntry? entry}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => AddEntrySheet(entry: entry),
  );
}

class AddEntrySheet extends StatefulWidget {
  const AddEntrySheet({super.key, this.entry});

  final CashbookEntry? entry;

  @override
  State<AddEntrySheet> createState() => _AddEntrySheetState();
}

class _AddEntrySheetState extends State<AddEntrySheet> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _description = TextEditingController();
  final _labourer = TextEditingController();
  late bool _isReceived;
  late String _category;
  late String _paymentMode;
  String? _projectId;
  late DateTime _date;
  bool _saving = false;
  CashbookBillUpload? _bill;
  bool _removeBill = false;
  List<String> _knownLabourers = const [];
  StreamSubscription<List<CashbookEntry>>? _entriesSub;

  static const _categories = ['Material', 'Labour', 'Transport', 'Advance', 'Other'];
  static const _modes = ['Cash', 'UPI', 'Bank'];

  bool get _isEditing => widget.entry != null;

  @override
  void initState() {
    super.initState();
    final entry = widget.entry;
    _isReceived = entry != null && !entry.isPaid;
    _category = _categories.contains(entry?.category) ? entry!.category : 'Material';
    _paymentMode = _modes.contains(entry?.paymentMode) ? entry!.paymentMode : 'Cash';
    _projectId = activeProjects.value.any((project) => project.id == entry?.projectId) ? entry!.projectId : null;
    final existing = entry?.createdAt;
    _date = existing == null ? _today() : DateTime(existing.year, existing.month, existing.day);
    if (entry != null) {
      _amount.text = entry.amount.toString();
      _description.text = entry.description;
      _labourer.text = entry.labourerName;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_entriesSub != null) return;
    final session = SessionScope.maybeOf(context);
    if (session == null) return;
    _entriesSub = session.watchCashbook().listen((entries) {
      final names = knownLabourerNames(entries);
      if (!mounted || _sameNames(names, _knownLabourers)) return;
      setState(() => _knownLabourers = names);
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    _description.dispose();
    _labourer.dispose();
    _entriesSub?.cancel();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final session = SessionScope.maybeOf(context);
    if (session == null || !session.isAuthenticated) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in to save cashbook entries.')),
      );
      return;
    }
    if (_isEditing && session.user?.canEditCashbook != true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Only an admin or accounts manager can edit cashbook entries.')),
      );
      return;
    }
    final amount = parseRupees(_amount.text);
    if (amount == null) return;
    final labourer = _category == 'Labour' ? matchLabourerName(_labourer.text, _knownLabourers) : '';
    final project = activeProjects.value.firstWhere((item) => item.id == _projectId);
    setState(() => _saving = true);
    try {
      if (_isEditing) {
        await session.updateCashbookEntry(
          entryId: widget.entry!.id,
          isReceived: _isReceived,
          amount: amount,
          projectId: project.id,
          projectName: project.name,
          category: _category,
          paymentMode: _paymentMode,
          description: _description.text,
          labourerName: labourer,
          date: _date,
          bill: _category == 'Material' ? _bill : null,
          removeBill: _removeBill || _category != 'Material',
        );
      } else {
        await session.addCashbookEntry(
          isReceived: _isReceived,
          amount: amount,
          projectId: project.id,
          projectName: project.name,
          category: _category,
          paymentMode: _paymentMode,
          description: _description.text,
          labourerName: labourer,
          date: _date,
          bill: _category == 'Material' ? _bill : null,
        );
      }
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context, true);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            _isEditing
                ? 'Entry updated.'
                : '${_isReceived ? 'Received' : 'Paid'} ${formatInr(amount)} saved.',
          ),
        ),
      );
    } on AuthFailure catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickBill() async {
    try {
      final picked = await pickMaterialBill();
      if (picked == null || !mounted) return;
      setState(() {
        _bill = picked;
        _removeBill = false;
      });
    } on AuthFailure catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _delete() async {
    final entry = widget.entry;
    final session = SessionScope.maybeOf(context);
    if (entry == null || session == null || session.user?.canEditCashbook != true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Only an admin or accounts manager can delete cashbook entries.')),
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete cashbook entry?'),
        content: Text('${entry.title} will be removed from the cashbook.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _saving = true);
    try {
      await session.deleteCashbookEntry(entryId: entry.id);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context, true);
      messenger.showSnackBar(const SnackBar(content: Text('Cashbook entry deleted.')));
    } on AuthFailure catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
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
              Text(
                _isEditing ? 'Edit cashbook entry' : 'New cashbook entry',
                style: AppType.sheet,
              ),
              const SizedBox(height: 16),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Paid'), icon: Icon(Icons.arrow_upward)),
                  ButtonSegment(value: true, label: Text('Received'), icon: Icon(Icons.arrow_downward)),
                ],
                selected: {_isReceived},
                onSelectionChanged: _saving ? null : (value) => setState(() => _isReceived = value.first),
              ),
              const SizedBox(height: 14),
              FormField<DateTime>(
                initialValue: _date,
                validator: (value) => value == null ? 'Select a date.' : null,
                builder: (field) {
                  final selected = field.value ?? _date;
                  return InkWell(
                    onTap: _saving
                        ? null
                        : () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: selected,
                              firstDate: DateTime(2020),
                              lastDate: DateTime(DateTime.now().year + 2),
                            );
                            if (picked == null) return;
                            final day = DateTime(picked.year, picked.month, picked.day);
                            setState(() => _date = day);
                            field.didChange(day);
                          },
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: 'Date',
                        errorText: field.errorText,
                        suffixIcon: const Icon(Icons.calendar_today_outlined),
                      ),
                      child: Text(DateFormat('d MMM yyyy').format(selected)),
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _amount,
                enabled: !_saving,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9,.]'))],
                validator: (value) => parseRupees(value) == null ? 'Enter a valid amount.' : null,
                decoration: const InputDecoration(labelText: 'Amount (₹)', prefixText: '₹ '),
              ),
              const SizedBox(height: 12),
              ValueListenableBuilder<List<SampleProject>>(
                valueListenable: activeProjects,
                builder: (context, projects, _) => DropdownButtonFormField<String>(
                  key: ValueKey(projects.map((project) => project.id).join('|')),
                  initialValue: projects.any((project) => project.id == _projectId) ? _projectId : null,
                  decoration: const InputDecoration(labelText: 'Project'),
                  hint: const Text('Select project', style: TextStyle(color: AppColors.placeholder)),
                  items: projects
                      .map((project) => DropdownMenuItem(value: project.id, child: Text(project.name)))
                      .toList(),
                  validator: (value) => value == null || value.isEmpty ? 'Select a project.' : null,
                  onChanged: _saving ? null : (value) => setState(() => _projectId = value),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _category,
                decoration: const InputDecoration(labelText: 'Category'),
                items: _categories.map((item) => DropdownMenuItem(value: item, child: Text(item))).toList(),
                onChanged: _saving
                    ? null
                    : (value) => setState(() {
                          _category = value ?? _category;
                          if (_category != 'Material') {
                            _bill = null;
                            _removeBill = widget.entry?.hasBill == true;
                          }
                        }),
              ),
              if (_category == 'Material') ...[
                const SizedBox(height: 12),
                _MaterialBillField(
                  fileName: _bill?.fileName ?? (_removeBill ? '' : widget.entry?.billFileName ?? ''),
                  sizeLabel: _bill != null
                      ? formatFileSize(_bill!.bytes.length)
                      : (!_removeBill && widget.entry?.hasBill == true ? formatFileSize(widget.entry!.billSizeBytes) : ''),
                  canView: _bill == null && !_removeBill && widget.entry?.hasBill == true,
                  enabled: !_saving,
                  onPick: _pickBill,
                  onView: widget.entry == null ? null : () => openCashbookBill(context, widget.entry!),
                  onRemove: () => setState(() {
                    _bill = null;
                    _removeBill = widget.entry?.hasBill == true;
                  }),
                ),
              ],
              if (_category == 'Labour') ...[
                const SizedBox(height: 12),
                Autocomplete<String>(
                  initialValue: TextEditingValue(text: _labourer.text),
                  displayStringForOption: (name) => name,
                  optionsBuilder: (text) {
                    final query = text.text.trim().toLowerCase();
                    if (query.isEmpty) return _knownLabourers;
                    return _knownLabourers.where((name) => name.toLowerCase().contains(query));
                  },
                  onSelected: (name) => _labourer.text = name,
                  fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
                    return TextFormField(
                      controller: controller,
                      focusNode: focusNode,
                      enabled: !_saving,
                      textCapitalization: TextCapitalization.words,
                      onChanged: (value) => _labourer.text = value,
                      onFieldSubmitted: (_) => onFieldSubmitted(),
                      validator: (value) {
                        if (_category != 'Labour') return null;
                        final name = value?.trim() ?? '';
                        if (name.length < 2) return 'Enter the labourer name.';
                        return null;
                      },
                      decoration: InputDecoration(
                        labelText: 'Labourer',
                        hintText: _knownLabourers.isEmpty ? 'Type the labourer name' : 'Type or choose a saved name',
                        hintStyle: const TextStyle(color: AppColors.placeholder),
                      ),
                    );
                  },
                ),
              ],
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _paymentMode,
                decoration: const InputDecoration(labelText: 'Payment mode'),
                items: _modes.map((item) => DropdownMenuItem(value: item, child: Text(item))).toList(),
                onChanged: _saving ? null : (value) => setState(() => _paymentMode = value ?? _paymentMode),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _description,
                enabled: !_saving,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Description',
                  hintText: 'Cement, carpenter wages, client advance…',
                ),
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
                      : Text(_isEditing ? 'Save changes' : 'Save entry'),
                ),
              ),
              const SizedBox(height: 8),
              if (_isEditing)
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: _saving ? null : _delete,
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Delete entry'),
                    style: OutlinedButton.styleFrom(foregroundColor: AppColors.red),
                  ),
                ),
              const SizedBox(height: 8),
              Text(
                _isEditing
                    ? 'An admin or accounts manager can update or delete this entry.'
                    : 'Saved only for this company. Editing is limited to an admin or accounts manager.',
                style: const TextStyle(color: AppColors.muted, fontSize: 12, height: 1.35),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MaterialBillField extends StatelessWidget {
  const _MaterialBillField({
    required this.fileName,
    required this.sizeLabel,
    required this.canView,
    required this.enabled,
    required this.onPick,
    required this.onRemove,
    this.onView,
  });

  final String fileName;
  final String sizeLabel;
  final bool canView;
  final bool enabled;
  final VoidCallback onPick;
  final VoidCallback onRemove;
  final VoidCallback? onView;

  @override
  Widget build(BuildContext context) {
    final attached = fileName.trim().isNotEmpty;
    return InputDecorator(
      decoration: const InputDecoration(
        labelText: 'Bill',
        helperText: 'Optional. Attach a PDF or photo of the material bill.',
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (attached) ...[
            Text(fileName, style: AppType.list),
            if (sizeLabel.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(sizeLabel, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
              ),
            const SizedBox(height: 8),
          ],
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: enabled ? onPick : null,
                icon: const Icon(Icons.upload_file_outlined),
                label: Text(attached ? 'Replace bill' : 'Upload bill'),
              ),
              if (canView && onView != null)
                TextButton(
                  onPressed: enabled ? onView : null,
                  child: const Text('View bill'),
                ),
              if (attached)
                TextButton(
                  onPressed: enabled ? onRemove : null,
                  child: const Text('Remove'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

DateTime _today() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}

bool _sameNames(List<String> left, List<String> right) {
  if (left.length != right.length) return false;
  for (var i = 0; i < left.length; i++) {
    if (left[i] != right[i]) return false;
  }
  return true;
}
