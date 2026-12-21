import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../core/session/session_controller.dart';
import '../../core/session/session_scope.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/auth_errors.dart';
import '../../core/widgets/result_alert.dart';
import '../../data/demo/sample_projects.dart';
import '../../data/models/material_stock.dart';
import '../../data/models/permanent_labour.dart';

Future<void> showMaterialPurchaseSheet(BuildContext context,
    {String? projectId, MaterialMove? purchase}) {
  return _showSheet(
      context, _PurchaseSheet(projectId: projectId, purchase: purchase));
}

Future<void> showDailyWorkSheet(BuildContext context,
    {String? projectId, DailyWork? work}) {
  return _showSheet(context, _DailyWorkSheet(projectId: projectId, work: work));
}

Future<void> showMaterialTransferSheet(BuildContext context,
    {String? projectId, MaterialMove? transfer}) {
  return _showSheet(
      context, _TransferSheet(projectId: projectId, transfer: transfer));
}

Future<void> _showSheet(BuildContext context, Widget child) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => child,
  );
}

class _PurchaseSheet extends StatefulWidget {
  const _PurchaseSheet({this.projectId, this.purchase});

  final String? projectId;
  final MaterialMove? purchase;

  @override
  State<_PurchaseSheet> createState() => _PurchaseSheetState();
}

class _PurchaseSheetState extends State<_PurchaseSheet> {
  final _formKey = GlobalKey<FormState>();
  final _material = TextEditingController();
  final _quantity = TextEditingController();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  final _vendor = TextEditingController();
  final _vendorPhone = TextEditingController();
  final _vendorPlace = TextEditingController();
  String? _projectId;
  String _unit = 'Bag';
  DateTime _date = _today();
  bool _saving = false;
  List<VendorDetails> _knownVendors = const [];

  bool get _isEditing => widget.purchase != null;

  @override
  void initState() {
    super.initState();
    final purchase = widget.purchase;
    _projectId = _knownProject(purchase?.projectId ?? widget.projectId);
    if (purchase == null) return;
    _material.text = purchase.materialName;
    _quantity.text = formatQuantity(purchase.quantity);
    if (purchase.amount > 0) _amount.text = purchase.amount.toString();
    _note.text = purchase.note;
    _vendor.text = purchase.vendorName;
    _vendorPhone.text = purchase.vendorPhone;
    _vendorPlace.text = purchase.vendorPlace;
    _unit = materialUnits.contains(purchase.unit) ? purchase.unit : _unit;
    final existing = purchase.date;
    if (existing != null)
      _date = DateTime(existing.year, existing.month, existing.day);
  }

  @override
  void dispose() {
    _material.dispose();
    _quantity.dispose();
    _amount.dispose();
    _note.dispose();
    _vendor.dispose();
    _vendorPhone.dispose();
    _vendorPlace.dispose();
    super.dispose();
  }

  void _applyVendor(VendorDetails vendor) {
    _vendor.text = vendor.name;
    if (_vendorPhone.text.trim().isEmpty) _vendorPhone.text = vendor.phone;
    if (_vendorPlace.text.trim().isEmpty) _vendorPlace.text = vendor.place;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final session = _session(context);
    if (session == null) return;
    final quantity = parseQuantity(_quantity.text);
    if (quantity == null) {
      await showResultAlert(context, 'Enter a quantity greater than zero.');
      return;
    }
    final amountText = _amount.text.trim();
    final amount =
        amountText.isEmpty ? 0 : int.tryParse(amountText.replaceAll(',', ''));
    if (amount == null || amount < 0) {
      await showResultAlert(
          context, 'Enter the purchase amount in rupees, or leave it blank.');
      return;
    }
    final project = _project(_projectId);
    if (project == null) {
      await showResultAlert(context, 'Select a project.');
      return;
    }
    if (_vendor.text.trim().length < 2) {
      await showResultAlert(context, 'Enter the vendor name.');
      return;
    }
    if (_isEditing && session.user?.canEditStock != true) {
      await showResultAlert(context, 'Only an admin can edit a purchase.');
      return;
    }
    setState(() => _saving = true);
    try {
      final vendorName = matchVendorName(_vendor.text, _knownVendors);
      if (_isEditing) {
        await session.updateMaterialPurchase(
          moveId: widget.purchase!.id,
          projectId: project.id,
          projectName: project.name,
          materialName: _material.text,
          unit: _unit,
          quantity: quantity,
          amount: amount,
          note: _note.text,
          vendorName: vendorName,
          vendorPhone: _vendorPhone.text,
          vendorPlace: _vendorPlace.text,
          date: _date,
        );
      } else {
        await session.addMaterialPurchase(
          projectId: project.id,
          projectName: project.name,
          materialName: _material.text,
          unit: _unit,
          quantity: quantity,
          amount: amount,
          note: _note.text,
          vendorName: vendorName,
          vendorPhone: _vendorPhone.text,
          vendorPlace: _vendorPlace.text,
          date: _date,
        );
      }
      if (!mounted) return;
      final navigator = Navigator.of(context);
      navigator.pop();
      await showSavedAlert(
        navigator.context,
        _isEditing
            ? 'Purchase updated and stock adjusted.'
            : 'Purchase added to ${project.name} stock.',
      );
    } on AuthFailure catch (error) {
      if (!mounted) return;
      await showResultAlert(context, error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final purchase = widget.purchase;
    final session = _session(context);
    if (purchase == null || session == null) return;
    if (session.user?.canEditStock != true) {
      await showResultAlert(context, 'Only an admin can delete a purchase.');
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete purchase?'),
        content: Text(
            '${purchase.materialName} will be removed and stock will be reduced.'),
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
    if (confirmed != true || !mounted) return;
    setState(() => _saving = true);
    try {
      await session.deleteMaterialPurchase(moveId: purchase.id);
      if (!mounted) return;
      final navigator = Navigator.of(context);
      navigator.pop();
      await showSavedAlert(
          navigator.context, 'Purchase deleted and stock updated.');
    } on AuthFailure catch (error) {
      if (!mounted) return;
      await showResultAlert(context, error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.maybeOf(context);
    return StreamBuilder<List<MaterialMove>>(
      stream:
          session?.watchMaterialMoves() ?? Stream.value(const <MaterialMove>[]),
      builder: (context, snapshot) {
        _knownVendors = knownVendors(snapshot.data ?? const <MaterialMove>[]);
        return _SheetFrame(
          title: _isEditing ? 'Edit purchase' : 'Add material purchase',
          saving: _saving,
          onSave: _save,
          onDelete: _isEditing ? _delete : null,
          saveLabel: _isEditing ? 'Save changes' : 'Save',
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                _ProjectField(
                    value: _projectId,
                    onChanged: (value) => setState(() => _projectId = value)),
                const SizedBox(height: 12),
                Autocomplete<VendorDetails>(
                  initialValue: TextEditingValue(text: _vendor.text),
                  displayStringForOption: (vendor) => vendor.name,
                  optionsBuilder: (text) {
                    final query = text.text.trim().toLowerCase();
                    if (query.isEmpty) return _knownVendors;
                    return _knownVendors.where(
                        (vendor) => vendor.name.toLowerCase().contains(query));
                  },
                  onSelected: _applyVendor,
                  fieldViewBuilder:
                      (context, controller, focusNode, onFieldSubmitted) {
                    return TextFormField(
                      controller: controller,
                      focusNode: focusNode,
                      enabled: !_saving,
                      textCapitalization: TextCapitalization.words,
                      onChanged: (value) => _vendor.text = value,
                      onFieldSubmitted: (_) => onFieldSubmitted(),
                      validator: (value) =>
                          (value == null || value.trim().length < 2)
                              ? 'Enter the vendor name'
                              : null,
                      decoration: InputDecoration(
                        labelText: 'Vendor name',
                        helperText: 'Required for every purchase',
                        hintText: _knownVendors.isEmpty
                            ? 'Supplier or shop name'
                            : 'Type or choose a saved vendor',
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _vendorPhone,
                  enabled: !_saving,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                      labelText: 'Vendor phone (optional)'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _vendorPlace,
                  enabled: !_saving,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                      labelText: 'Vendor place (optional)'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _material,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Material'),
                  validator: (value) =>
                      (value == null || value.trim().length < 2)
                          ? 'Enter the material name'
                          : null,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _quantity,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))
                        ],
                        decoration:
                            const InputDecoration(labelText: 'Quantity'),
                        validator: (value) => parseQuantity(value ?? '') == null
                            ? 'Enter quantity'
                            : null,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                        child: _UnitField(
                            value: _unit,
                            onChanged: (value) =>
                                setState(() => _unit = value))),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _amount,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration:
                      const InputDecoration(labelText: 'Amount (optional)'),
                ),
                const SizedBox(height: 12),
                _DateField(
                    date: _date,
                    onChanged: (value) => setState(() => _date = value)),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _note,
                  decoration:
                      const InputDecoration(labelText: 'Note (optional)'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _DailyWorkSheet extends StatefulWidget {
  const _DailyWorkSheet({this.projectId, this.work});

  final String? projectId;
  final DailyWork? work;

  @override
  State<_DailyWorkSheet> createState() => _DailyWorkSheetState();
}

class _DailyWorkSheetState extends State<_DailyWorkSheet> {
  final _formKey = GlobalKey<FormState>();
  final _work = TextEditingController();
  String? _projectId;
  DateTime _date = _today();
  bool _saving = false;
  final _rows = <_UseRow>[_UseRow()];
  final _temporaryRows = <_LabourRow>[];
  final _selectedPermanentIds = <String>{};
  final _selectedTemporaryNames = <String>{};
  final _keptPermanent = <DailyWorkLabour>[];
  final _keptTemporary = <String>[];
  final _dismissedTemporaryNames = <String>{};
  bool _keptPermanentMatched = false;
  List<PermanentLabour> _savedLabours = const [];
  List<String> _knownTemporaryNames = const [];

  bool get _isEditing => widget.work != null;

  @override
  void initState() {
    super.initState();
    final work = widget.work;
    _projectId = _knownProject(work?.projectId ?? widget.projectId);
    if (work == null) return;
    _work.text = work.workNote;
    final existing = work.date;
    if (existing != null)
      _date = DateTime(existing.year, existing.month, existing.day);
    _rows.first.dispose();
    _rows
      ..clear()
      ..addAll([
        for (final item in work.materials)
          _UseRow()
            ..materialName = item.materialName
            ..unit = item.unit
            ..quantity.text = formatQuantity(item.quantity),
      ]);
    if (_rows.isEmpty) _rows.add(_UseRow());
    for (final labour in work.labours) {
      if (labour.isPermanent) {
        if (labour.labourId.isNotEmpty) {
          _selectedPermanentIds.add(labour.labourId);
        }
        _keptPermanent.add(labour);
      } else if (labour.name.trim().length >= 2) {
        _keptTemporary.add(labour.name.trim());
        _selectedTemporaryNames.add(labourNameKey(labour.name));
      }
    }
  }

  @override
  void dispose() {
    _work.dispose();
    for (final row in _rows) {
      row.dispose();
    }
    for (final row in _temporaryRows) {
      row.dispose();
    }
    super.dispose();
  }

  void _rememberTemporaryName(String raw) {
    final name = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (name.length < 2) return;
    final key = labourNameKey(name);
    _dismissedTemporaryNames.remove(key);
    if (_keptTemporary.every((item) => labourNameKey(item) != key)) {
      _keptTemporary.add(name);
    }
    _selectedTemporaryNames.add(key);
  }

  void _removeTemporaryName(String raw) {
    final key = labourNameKey(raw);
    _selectedTemporaryNames.remove(key);
    _keptTemporary.removeWhere((item) => labourNameKey(item) == key);
    _dismissedTemporaryNames.add(key);
  }

  void _commitTemporaryRow(int index) {
    if (index < 0 || index >= _temporaryRows.length) return;
    final name = _temporaryRows[index].name.text;
    if (name.trim().length < 2) return;
    setState(() {
      _rememberTemporaryName(name);
      _temporaryRows.removeAt(index).dispose();
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final session = _session(context);
    if (session == null) return;
    final project = _project(_projectId);
    if (project == null) {
      await showResultAlert(context, 'Select a project.');
      return;
    }
    final materials = <DailyWorkMaterial>[];
    for (final row in _rows) {
      final quantity = parseQuantity(row.quantity.text);
      if (row.stock == null || quantity == null) {
        await showResultAlert(
            context, 'Choose each material and enter the quantity used.');
        return;
      }
      materials.add(DailyWorkMaterial(
          materialName: row.stock!.materialName,
          unit: row.stock!.unit,
          quantity: quantity));
    }
    final labours = <DailyWorkLabour>[];
    final seen = <String>{};
    for (final labour in _savedLabours) {
      if (!_selectedPermanentIds.contains(labour.id)) continue;
      seen.add(labourNameKey(labour.name));
      labours.add(DailyWorkLabour(
        name: labour.name,
        kind: 'permanent',
        labourId: labour.id,
        mobile: labour.mobile,
      ));
    }
    for (final labour in _keptPermanent) {
      if (_savedLabours.any((item) =>
          item.id == labour.labourId ||
          labourNameKey(item.name) == labourNameKey(labour.name))) {
        continue;
      }
      if (labour.labourId.isNotEmpty &&
          !_selectedPermanentIds.contains(labour.labourId)) {
        continue;
      }
      if (!seen.add(labourNameKey(labour.name))) continue;
      labours.add(labour);
    }
    for (final row in _temporaryRows) {
      final name = row.name.text.trim().replaceAll(RegExp(r'\s+'), ' ');
      if (name.isEmpty) continue;
      if (name.length < 2) {
        await showResultAlert(context, 'Enter each temporary labour name.');
        return;
      }
      _rememberTemporaryName(name);
    }
    for (final row in _temporaryRows) {
      row.dispose();
    }
    _temporaryRows.clear();
    final temporaryNames = <String, String>{};
    for (final name in [..._knownTemporaryNames, ..._keptTemporary]) {
      final trimmed = name.trim().replaceAll(RegExp(r'\s+'), ' ');
      if (trimmed.length < 2) continue;
      temporaryNames.putIfAbsent(labourNameKey(trimmed), () => trimmed);
    }
    for (final name in temporaryNames.values) {
      if (!_selectedTemporaryNames.contains(labourNameKey(name))) continue;
      labours.add(DailyWorkLabour(name: name, kind: 'temporary'));
    }
    if (labours.isEmpty) {
      await showResultAlert(context, 'Add the labours who worked today.');
      return;
    }
    if (_isEditing && session.user?.canEditStock != true) {
      await showResultAlert(context, 'Only an admin can edit daily work.');
      return;
    }
    setState(() => _saving = true);
    try {
      if (_isEditing) {
        await session.updateDailyWork(
          workId: widget.work!.id,
          projectId: project.id,
          projectName: project.name,
          workNote: _work.text,
          materials: materials,
          labours: labours,
          date: _date,
        );
      } else {
        await session.addDailyWork(
          projectId: project.id,
          projectName: project.name,
          workNote: _work.text,
          materials: materials,
          labours: labours,
          date: _date,
        );
      }
      if (!mounted) return;
      final navigator = Navigator.of(context);
      navigator.pop();
      await showSavedAlert(
        navigator.context,
        _isEditing
            ? 'Daily work updated and stock adjusted.'
            : 'Daily work saved and stock updated.',
      );
    } on AuthFailure catch (error) {
      if (!mounted) return;
      await showResultAlert(context, error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final work = widget.work;
    final session = _session(context);
    if (work == null || session == null) return;
    if (session.user?.canEditStock != true) {
      await showResultAlert(context, 'Only an admin can delete daily work.');
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete daily work?'),
        content: Text(
            '${work.workNote} will be removed and the materials will return to stock.'),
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
    if (confirmed != true || !mounted) return;
    setState(() => _saving = true);
    try {
      await session.deleteDailyWork(workId: work.id);
      if (!mounted) return;
      final navigator = Navigator.of(context);
      navigator.pop();
      await showSavedAlert(
          navigator.context, 'Daily work deleted and stock updated.');
    } on AuthFailure catch (error) {
      if (!mounted) return;
      await showResultAlert(context, error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.maybeOf(context);
    return StreamBuilder<List<MaterialStock>>(
      stream: session?.watchMaterialStock() ??
          Stream.value(const <MaterialStock>[]),
      builder: (context, snapshot) {
        return StreamBuilder<List<PermanentLabour>>(
          stream: session?.watchPermanentLabours() ??
              Stream.value(const <PermanentLabour>[]),
          builder: (context, labourSnap) {
            return StreamBuilder<List<DailyWork>>(
              stream: session?.watchDailyWorks() ??
                  Stream.value(const <DailyWork>[]),
              builder: (context, workSnap) {
                final stock = _dailyWorkStockChoices(
                  snapshot.data ?? const <MaterialStock>[],
                  projectId: _projectId,
                  work: widget.work,
                );
                final savedLabours =
                    labourSnap.data ?? const <PermanentLabour>[];
                _savedLabours = savedLabours;
                _knownTemporaryNames = [
                  for (final name in _temporaryLabourChoices(
                    workSnap.data ?? const <DailyWork>[],
                    keptNames: _keptTemporary,
                  ))
                    if (!_dismissedTemporaryNames.contains(labourNameKey(name)))
                      name,
                ];
                for (final row in _rows) {
                  row.stock ??= _matchStock(stock, row.materialName, row.unit);
                }
                if (!_keptPermanentMatched && labourSnap.data != null) {
                  _keptPermanentMatched = true;
                  for (final kept in _keptPermanent) {
                    if (kept.labourId.isNotEmpty) {
                      _selectedPermanentIds.add(kept.labourId);
                      continue;
                    }
                    for (final labour in savedLabours) {
                      if (labourNameKey(labour.name) ==
                          labourNameKey(kept.name)) {
                        _selectedPermanentIds.add(labour.id);
                      }
                    }
                  }
                }
                return _SheetFrame(
                  title: _isEditing ? 'Edit daily work' : 'Daily work',
                  saving: _saving,
                  onSave: _save,
                  onDelete: _isEditing ? _delete : null,
                  saveLabel: _isEditing ? 'Save changes' : 'Save',
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _ProjectField(
                          value: _projectId,
                          onChanged: (value) => setState(() {
                            _projectId = value;
                            for (final row in _rows) {
                              row.stock = null;
                              row.materialName = '';
                              row.unit = '';
                            }
                          }),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _work,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                              labelText: 'Work done today'),
                          validator: (value) =>
                              (value == null || value.trim().length < 2)
                                  ? 'Enter the daily work'
                                  : null,
                        ),
                        const SizedBox(height: 12),
                        _DateField(
                            date: _date,
                            onChanged: (value) =>
                                setState(() => _date = value)),
                        const SizedBox(height: 16),
                        const Text('Materials used', style: AppType.card),
                        const SizedBox(height: 8),
                        if (stock.isEmpty)
                          const Text(
                              'No material stock on this project yet. Add a purchase first.',
                              style: TextStyle(color: AppColors.muted)),
                        for (var i = 0; i < _rows.length; i++) ...[
                          _StockUseRow(
                            row: _rows[i],
                            stock: stock,
                            onRemove: _rows.length == 1
                                ? null
                                : () => setState(() {
                                      _rows.removeAt(i).dispose();
                                    }),
                          ),
                          const SizedBox(height: 8),
                        ],
                        TextButton.icon(
                          onPressed: stock.isEmpty
                              ? null
                              : () => setState(() => _rows.add(_UseRow())),
                          icon: const Icon(Icons.add),
                          label: const Text('Add material'),
                        ),
                        const SizedBox(height: 16),
                        const Text('Labours', style: AppType.card),
                        const SizedBox(height: 4),
                        const Text(
                          'Tap a permanent labour to add it. Use × to remove a labour. Then add temporary labours below.',
                          style: TextStyle(
                              color: AppColors.muted,
                              fontSize: 13,
                              height: 1.35),
                        ),
                        const SizedBox(height: 8),
                        _PermanentLabourBox(
                          savedLabours: savedLabours,
                          keptPermanent: _keptPermanent,
                          selectedIds: _selectedPermanentIds,
                          onToggle: (id, selected) => setState(() {
                            if (selected) {
                              _selectedPermanentIds.add(id);
                            } else {
                              _selectedPermanentIds.remove(id);
                              _keptPermanent.removeWhere((item) =>
                                  item.labourId == id ||
                                  savedLabours.any((labour) =>
                                      labour.id == id &&
                                      labourNameKey(labour.name) ==
                                          labourNameKey(item.name)));
                            }
                          }),
                        ),
                        const SizedBox(height: 16),
                        _TemporaryLabourBox(
                          names: _knownTemporaryNames,
                          selectedNames: _selectedTemporaryNames,
                          rows: _temporaryRows,
                          onToggle: (name, selected) => setState(() {
                            final key = labourNameKey(name);
                            if (selected) {
                              _dismissedTemporaryNames.remove(key);
                              _selectedTemporaryNames.add(key);
                            } else {
                              _selectedTemporaryNames.remove(key);
                            }
                          }),
                          onRemoveName: (name) =>
                              setState(() => _removeTemporaryName(name)),
                          onAdd: () => setState(() {
                            if (_temporaryRows.isNotEmpty &&
                                _temporaryRows.last.name.text.trim().length >=
                                    2) {
                              _rememberTemporaryName(
                                  _temporaryRows.last.name.text);
                              _temporaryRows.removeLast().dispose();
                            }
                            if (_temporaryRows.isEmpty ||
                                _temporaryRows.last.name.text
                                    .trim()
                                    .isNotEmpty) {
                              _temporaryRows.add(_LabourRow());
                            }
                          }),
                          onCommit: _commitTemporaryRow,
                          onRemove: (index) => setState(() {
                            _temporaryRows.removeAt(index).dispose();
                          }),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}

class _TransferSheet extends StatefulWidget {
  const _TransferSheet({this.projectId, this.transfer});

  final String? projectId;
  final MaterialMove? transfer;

  @override
  State<_TransferSheet> createState() => _TransferSheetState();
}

class _TransferSheetState extends State<_TransferSheet> {
  final _formKey = GlobalKey<FormState>();
  final _quantity = TextEditingController();
  final _note = TextEditingController();
  String? _fromId;
  String? _toId;
  MaterialStock? _stock;
  DateTime _date = _today();
  bool _saving = false;
  String _materialName = '';
  String _unit = '';

  bool get _isEditing => widget.transfer != null;

  @override
  void initState() {
    super.initState();
    final transfer = widget.transfer;
    _fromId = _knownProject(transfer?.fromProjectId ?? widget.projectId);
    if (transfer == null) return;
    _toId = _knownProject(transfer.toProjectId);
    _quantity.text = formatQuantity(transfer.quantity);
    _note.text = transfer.note;
    _materialName = transfer.materialName;
    _unit = transfer.unit;
    final existing = transfer.date;
    if (existing != null)
      _date = DateTime(existing.year, existing.month, existing.day);
  }

  @override
  void dispose() {
    _quantity.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final session = _session(context);
    if (session == null) return;
    final quantity = parseQuantity(_quantity.text);
    final from = _project(_fromId);
    final to = _project(_toId);
    final stock = _stock;
    if (from == null || to == null || stock == null || quantity == null) {
      await showResultAlert(
          context, 'Choose the projects, material and quantity.');
      return;
    }
    if (_isEditing && session.user?.canEditStock != true) {
      await showResultAlert(context, 'Only an admin can edit a transfer.');
      return;
    }
    setState(() => _saving = true);
    try {
      if (_isEditing) {
        await session.updateMaterialTransfer(
          moveId: widget.transfer!.id,
          fromProjectId: from.id,
          fromProjectName: from.name,
          toProjectId: to.id,
          toProjectName: to.name,
          materialName: stock.materialName,
          unit: stock.unit,
          quantity: quantity,
          note: _note.text,
          date: _date,
        );
      } else {
        await session.transferMaterial(
          fromProjectId: from.id,
          fromProjectName: from.name,
          toProjectId: to.id,
          toProjectName: to.name,
          materialName: stock.materialName,
          unit: stock.unit,
          quantity: quantity,
          note: _note.text,
          date: _date,
        );
      }
      if (!mounted) return;
      final navigator = Navigator.of(context);
      navigator.pop();
      await showSavedAlert(
        navigator.context,
        _isEditing
            ? 'Transfer updated and stock adjusted.'
            : 'Material transferred to ${to.name}.',
      );
    } on AuthFailure catch (error) {
      if (!mounted) return;
      await showResultAlert(context, error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final transfer = widget.transfer;
    final session = _session(context);
    if (transfer == null || session == null) return;
    if (session.user?.canEditStock != true) {
      await showResultAlert(context, 'Only an admin can delete a transfer.');
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete transfer?'),
        content: Text(
            '${transfer.materialName} will return to ${transfer.fromProjectName}.'),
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
    if (confirmed != true || !mounted) return;
    setState(() => _saving = true);
    try {
      await session.deleteMaterialTransfer(moveId: transfer.id);
      if (!mounted) return;
      final navigator = Navigator.of(context);
      navigator.pop();
      await showSavedAlert(
          navigator.context, 'Transfer deleted and stock updated.');
    } on AuthFailure catch (error) {
      if (!mounted) return;
      await showResultAlert(context, error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.maybeOf(context);
    return StreamBuilder<List<MaterialStock>>(
      stream: session?.watchMaterialStock() ??
          Stream.value(const <MaterialStock>[]),
      builder: (context, snapshot) {
        final stock = _transferStockChoices(
          snapshot.data ?? const <MaterialStock>[],
          fromProjectId: _fromId,
          transfer: widget.transfer,
        );
        _stock ??= _matchStock(stock, _materialName, _unit);
        return _SheetFrame(
          title: _isEditing ? 'Edit transfer' : 'Transfer material',
          saving: _saving,
          onSave: _save,
          onDelete: _isEditing ? _delete : null,
          saveLabel: _isEditing ? 'Save changes' : 'Save',
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                _ProjectField(
                  label: 'From project',
                  value: _fromId,
                  onChanged: (value) => setState(() {
                    _fromId = value;
                    _stock = null;
                    _materialName = '';
                    _unit = '';
                  }),
                ),
                const SizedBox(height: 12),
                _ProjectField(
                  label: 'To project',
                  value: _toId,
                  onChanged: (value) => setState(() => _toId = value),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: stock.any((item) => item.id == _stock?.id)
                      ? _stock!.id
                      : null,
                  decoration: const InputDecoration(labelText: 'Material'),
                  items: [
                    for (final item in stock)
                      DropdownMenuItem(
                        value: item.id,
                        child: Text(
                            '${item.materialName} · ${formatQuantity(item.quantity)} ${item.unit}'),
                      ),
                  ],
                  onChanged: (value) => setState(() {
                    _stock = stock.cast<MaterialStock?>().firstWhere(
                        (item) => item?.id == value,
                        orElse: () => null);
                    _materialName = _stock?.materialName ?? '';
                    _unit = _stock?.unit ?? '';
                  }),
                  validator: (value) =>
                      value == null ? 'Select a material' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _quantity,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))
                  ],
                  decoration: const InputDecoration(labelText: 'Quantity'),
                  validator: (value) => parseQuantity(value ?? '') == null
                      ? 'Enter quantity'
                      : null,
                ),
                const SizedBox(height: 12),
                _DateField(
                    date: _date,
                    onChanged: (value) => setState(() => _date = value)),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _note,
                  decoration:
                      const InputDecoration(labelText: 'Note (optional)'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _UseRow {
  MaterialStock? stock;
  String materialName = '';
  String unit = '';
  final quantity = TextEditingController();

  void dispose() => quantity.dispose();
}

class _LabourRow {
  final name = TextEditingController();

  void dispose() => name.dispose();
}

class _PermanentLabourBox extends StatelessWidget {
  const _PermanentLabourBox({
    required this.savedLabours,
    required this.keptPermanent,
    required this.selectedIds,
    required this.onToggle,
  });

  final List<PermanentLabour> savedLabours;
  final List<DailyWorkLabour> keptPermanent;
  final Set<String> selectedIds;
  final void Function(String id, bool selected) onToggle;

  @override
  Widget build(BuildContext context) {
    final missing = [
      for (final labour in keptPermanent)
        if (labour.labourId.isNotEmpty &&
            savedLabours.every((item) => item.id != labour.labourId))
          labour,
    ];
    final selected = [
      for (final labour in savedLabours)
        if (selectedIds.contains(labour.id)) labour,
    ];
    final available = [
      for (final labour in savedLabours)
        if (!selectedIds.contains(labour.id)) labour,
    ];
    final selectedMissing = [
      for (final labour in missing)
        if (selectedIds.contains(labour.labourId)) labour,
    ];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Permanent labours', style: AppType.card),
          const SizedBox(height: 4),
          if (savedLabours.isEmpty && missing.isEmpty)
            const Padding(
              padding: EdgeInsets.only(bottom: 6),
              child: Text(
                'No permanent labours saved yet. Add them in Labour.',
                style: TextStyle(color: AppColors.muted),
              ),
            )
          else ...[
            if (selected.isEmpty && selectedMissing.isEmpty)
              const Padding(
                padding: EdgeInsets.only(bottom: 6),
                child: Text(
                  'Tap a name below to add a permanent labour.',
                  style: TextStyle(color: AppColors.muted),
                ),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final labour in selected)
                    _LabourChip(
                      label: labour.name,
                      selected: true,
                      onTap: () {},
                      onRemove: () => onToggle(labour.id, false),
                    ),
                  for (final labour in selectedMissing)
                    _LabourChip(
                      label: labour.name,
                      selected: true,
                      onTap: () {},
                      onRemove: () => onToggle(labour.labourId, false),
                    ),
                ],
              ),
            if (available.isNotEmpty) ...[
              const SizedBox(height: 8),
              const Text(
                'Tap to add',
                style: TextStyle(color: AppColors.muted, fontSize: 12),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final labour in available)
                    _LabourChip(
                      label: labour.name,
                      selected: false,
                      onTap: () => onToggle(labour.id, true),
                    ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _TemporaryLabourBox extends StatelessWidget {
  const _TemporaryLabourBox({
    required this.names,
    required this.selectedNames,
    required this.rows,
    required this.onToggle,
    required this.onAdd,
    required this.onCommit,
    required this.onRemove,
    required this.onRemoveName,
  });

  final List<String> names;
  final Set<String> selectedNames;
  final List<_LabourRow> rows;
  final void Function(String name, bool selected) onToggle;
  final VoidCallback onAdd;
  final ValueChanged<int> onCommit;
  final ValueChanged<int> onRemove;
  final ValueChanged<String> onRemoveName;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 6, 4, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                  child: Text('Temporary labours', style: AppType.card)),
              IconButton(
                tooltip: 'Add labour',
                onPressed: onAdd,
                icon: const Icon(Icons.add, color: AppColors.blue),
              ),
            ],
          ),
          if (names.isEmpty && rows.isEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(0, 0, 8, 6),
              child: Text(
                'Tap + to add a temporary labour.',
                style: TextStyle(color: AppColors.muted),
              ),
            ),
          if (names.any((name) => selectedNames.contains(labourNameKey(name))))
            Padding(
              padding: const EdgeInsets.only(right: 8, bottom: 8),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final name in names)
                    if (selectedNames.contains(labourNameKey(name)))
                      _LabourChip(
                        label: name,
                        selected: true,
                        onTap: () {},
                        onRemove: () => onRemoveName(name),
                      ),
                ],
              ),
            ),
          if (names.any((name) => !selectedNames.contains(labourNameKey(name))))
            Padding(
              padding: const EdgeInsets.only(right: 8, bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Tap to add',
                    style: TextStyle(color: AppColors.muted, fontSize: 12),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final name in names)
                        if (!selectedNames.contains(labourNameKey(name)))
                          _LabourChip(
                            label: name,
                            selected: false,
                            onTap: () => onToggle(name, true),
                          ),
                    ],
                  ),
                ],
              ),
            ),
          for (var i = 0; i < rows.length; i++)
            Padding(
              padding: const EdgeInsets.only(right: 4, bottom: 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: rows[i].name,
                      autofocus: true,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => onCommit(i),
                      decoration: const InputDecoration(
                          labelText: 'Temporary labour name'),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Add this labour',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => onCommit(i),
                    icon: const Icon(Icons.check,
                        size: 18, color: AppColors.blue),
                  ),
                  IconButton(
                    tooltip: 'Remove labour',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => onRemove(i),
                    icon: const Icon(Icons.close, size: 18),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _LabourChip extends StatelessWidget {
  const _LabourChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.onRemove,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? const Color(0xFFE8F1FB) : const Color(0xFFF3F7FC),
      borderRadius: BorderRadius.circular(20),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: EdgeInsets.fromLTRB(12, 8, onRemove == null ? 12 : 4, 8),
              child: Text(
                label,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: selected ? AppColors.navy : AppColors.ink,
                ),
              ),
            ),
          ),
          if (onRemove != null)
            IconButton(
              tooltip: 'Remove labour',
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              onPressed: onRemove,
              icon: const Icon(Icons.close, size: 16, color: AppColors.muted),
            ),
        ],
      ),
    );
  }
}

class _StockUseRow extends StatelessWidget {
  const _StockUseRow({required this.row, required this.stock, this.onRemove});

  final _UseRow row;
  final List<MaterialStock> stock;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: DropdownButtonFormField<String>(
            key: ValueKey(
                '${stock.map((item) => item.id).join('|')}:${row.stock?.id}'),
            initialValue: stock.any((item) => item.id == row.stock?.id)
                ? row.stock!.id
                : null,
            decoration: const InputDecoration(labelText: 'Material'),
            items: [
              for (final item in stock)
                DropdownMenuItem(
                  value: item.id,
                  child: Text(
                      '${item.materialName} (${formatQuantity(item.quantity)} ${item.unit})'),
                ),
            ],
            onChanged: (value) {
              row.stock = null;
              for (final item in stock) {
                if (item.id == value) {
                  row.stock = item;
                  row.materialName = item.materialName;
                  row.unit = item.unit;
                }
              }
            },
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: TextFormField(
            controller: row.quantity,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))
            ],
            decoration: const InputDecoration(labelText: 'Used'),
          ),
        ),
        if (onRemove != null)
          IconButton(onPressed: onRemove, icon: const Icon(Icons.close)),
      ],
    );
  }
}

class _SheetFrame extends StatelessWidget {
  const _SheetFrame({
    required this.title,
    required this.saving,
    required this.onSave,
    required this.child,
    this.onDelete,
    this.saveLabel = 'Save',
  });

  final String title;
  final bool saving;
  final VoidCallback onSave;
  final VoidCallback? onDelete;
  final String saveLabel;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + bottom),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: AppType.sheet),
            const SizedBox(height: 16),
            child,
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: saving ? null : onSave,
                child: Text(saving ? 'Saving...' : saveLabel),
              ),
            ),
            if (onDelete != null) ...[
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: saving ? null : onDelete,
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Delete'),
                  style:
                      OutlinedButton.styleFrom(foregroundColor: AppColors.red),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ProjectField extends StatelessWidget {
  const _ProjectField(
      {required this.value, required this.onChanged, this.label = 'Project'});

  final String? value;
  final ValueChanged<String?> onChanged;
  final String label;

  @override
  Widget build(BuildContext context) {
    final projects = activeProjects.value;
    return DropdownButtonFormField<String>(
      initialValue:
          projects.any((project) => project.id == value) ? value : null,
      decoration: InputDecoration(labelText: label),
      items: [
        for (final project in projects)
          DropdownMenuItem(value: project.id, child: Text(project.name)),
      ],
      onChanged: onChanged,
      validator: (selected) => selected == null ? 'Select a project' : null,
    );
  }
}

class _UnitField extends StatelessWidget {
  const _UnitField({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      initialValue: materialUnits.contains(value) ? value : materialUnits.first,
      decoration: const InputDecoration(labelText: 'Unit'),
      items: [
        for (final unit in materialUnits)
          DropdownMenuItem(value: unit, child: Text(unit))
      ],
      onChanged: (selected) {
        if (selected != null) onChanged(selected);
      },
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({required this.date, required this.onChanged});

  final DateTime date;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: const Text('Date'),
      subtitle: Text(DateFormat('d MMM yyyy').format(date)),
      trailing: const Icon(Icons.calendar_today_outlined),
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: date,
          firstDate: DateTime(2020),
          lastDate: DateTime(DateTime.now().year + 2),
        );
        if (picked != null)
          onChanged(DateTime(picked.year, picked.month, picked.day));
      },
    );
  }
}

SessionController? _session(BuildContext context) {
  final session = SessionScope.maybeOf(context);
  if (session == null || !session.isAuthenticated) {
    showResultAlert(context, 'Sign in to save material stock.');
    return null;
  }
  return session;
}

String? _knownProject(String? projectId) {
  if (projectId != null &&
      activeProjects.value.any((project) => project.id == projectId))
    return projectId;
  return activeProjects.value.isEmpty ? null : activeProjects.value.first.id;
}

SampleProject? _project(String? projectId) {
  for (final project in activeProjects.value) {
    if (project.id == projectId) return project;
  }
  return null;
}

MaterialStock? _matchStock(
    List<MaterialStock> stock, String materialName, String unit) {
  if (materialName.trim().isEmpty || unit.trim().isEmpty) return null;
  for (final item in stock) {
    if (materialKey(item.materialName) == materialKey(materialName) &&
        item.unit.trim().toLowerCase() == unit.trim().toLowerCase()) {
      return item;
    }
  }
  return null;
}

List<String> _temporaryLabourChoices(
  List<DailyWork> works, {
  required List<String> keptNames,
}) {
  final seen = <String, String>{};
  for (final name in keptNames) {
    final trimmed = name.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (trimmed.length < 2) continue;
    seen.putIfAbsent(labourNameKey(trimmed), () => trimmed);
  }
  for (final work in works) {
    for (final labour in work.labours) {
      if (labour.isPermanent) continue;
      final trimmed = labour.name.trim().replaceAll(RegExp(r'\s+'), ' ');
      if (trimmed.length < 2) continue;
      seen.putIfAbsent(labourNameKey(trimmed), () => trimmed);
    }
  }
  final names = seen.values.toList()
    ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  return names;
}

List<MaterialStock> _dailyWorkStockChoices(
  List<MaterialStock> stock, {
  required String? projectId,
  DailyWork? work,
}) {
  final choices = <String, MaterialStock>{
    for (final item in stock)
      if (item.projectId == projectId && item.quantity > 0) item.id: item,
  };
  if (work != null && work.projectId == projectId && projectId != null) {
    for (final used in work.materials) {
      final id = stockDocId(projectId, used.materialName, used.unit);
      final existing = choices[id] ??
          stock
              .cast<MaterialStock?>()
              .firstWhere((item) => item?.id == id, orElse: () => null);
      choices[id] = MaterialStock(
        id: id,
        projectId: projectId,
        projectName: work.projectName,
        materialName: used.materialName,
        unit: used.unit,
        quantity: (existing?.quantity ?? 0) + used.quantity,
      );
    }
  }
  final items = choices.values.toList()
    ..sort((a, b) =>
        a.materialName.toLowerCase().compareTo(b.materialName.toLowerCase()));
  return items;
}

List<MaterialStock> _transferStockChoices(
  List<MaterialStock> stock, {
  required String? fromProjectId,
  MaterialMove? transfer,
}) {
  final choices = <String, MaterialStock>{
    for (final item in stock)
      if (item.projectId == fromProjectId && item.quantity > 0) item.id: item,
  };
  if (transfer != null &&
      transfer.fromProjectId == fromProjectId &&
      fromProjectId != null) {
    final id = stockDocId(fromProjectId, transfer.materialName, transfer.unit);
    final existing = choices[id] ??
        stock
            .cast<MaterialStock?>()
            .firstWhere((item) => item?.id == id, orElse: () => null);
    choices[id] = MaterialStock(
      id: id,
      projectId: fromProjectId,
      projectName: transfer.fromProjectName,
      materialName: transfer.materialName,
      unit: transfer.unit,
      quantity: (existing?.quantity ?? 0) + transfer.quantity,
    );
  }
  final items = choices.values.toList()
    ..sort((a, b) =>
        a.materialName.toLowerCase().compareTo(b.materialName.toLowerCase()));
  return items;
}

DateTime _today() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}
