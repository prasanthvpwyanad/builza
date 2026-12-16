import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../core/session/session_scope.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/auth_errors.dart';
import '../../core/utils/project_id.dart';
import '../../core/utils/money.dart';
import '../../core/utils/pick_project_document.dart';
import '../../data/demo/sample_projects.dart';
import '../../data/models/project_document.dart';
import '../../data/models/project_work_item.dart';
import 'work_item_deadline.dart';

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

Future<void> showEditProjectSheet(BuildContext context, SampleProject project) {
  final user = SessionScope.maybeOf(context)?.user;
  if (user == null || !user.canManageProjects) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Only an admin or accounts manager can edit projects.')),
    );
    return Future.value();
  }
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => AddProjectSheet(project: project),
  );
}

class AddProjectSheet extends StatefulWidget {
  const AddProjectSheet({super.key, this.project});

  final SampleProject? project;

  bool get isEditing => project != null;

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
  final _customWork = TextEditingController();
  final List<ProjectWorkItem> _workItems = [];
  final List<ProjectFileUpload> _documents = [];
  String _status = 'Not started';
  DateTime _startedOn = DateTime.now();
  DateTime? _nextVisit;
  final DateTime _openedOn = DateTime.now();
  bool _saving = false;

  bool get _isEditing => widget.isEditing;

  static const _statuses = ['Not started', 'In progress', 'On hold', 'Completed'];

  @override
  void initState() {
    super.initState();
    final project = widget.project;
    if (project == null) return;
    _name.text = project.name;
    _client.text = project.client;
    _phone.text = project.clientPhone == '—' ? '' : project.clientPhone;
    _location.text = project.location == '—' ? '' : project.location;
    _notes.text = project.notes;
    _status = _statuses.contains(project.status) ? project.status : displayedConstructionStatus(project.status, project.workItems);
    if (!_statuses.contains(_status)) _status = 'In progress';
    _startedOn = _readStartedOn(project.startedOn);
    _nextVisit = project.nextVisit;
    _workItems.addAll(project.workItems);
    final amount = parseRupees(project.agreement);
    if (amount != null) _agreement.text = amount.toString();
  }

  @override
  void dispose() {
    _name.dispose();
    _client.dispose();
    _phone.dispose();
    _location.dispose();
    _agreement.dispose();
    _notes.dispose();
    _customWork.dispose();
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

  Future<void> _pickNextVisit() async {
    final picked = await pickCompletionDate(context, initial: _nextVisit, helpText: 'Next visit date');
    if (picked == null || !mounted) return;
    setState(() => _nextVisit = picked);
  }

  Future<void> _toggleWorkItem(String item, bool selected) async {
    final key = item.trim().toLowerCase();
    if (!selected) {
      setState(() => _workItems.removeWhere((entry) => entry.name.toLowerCase() == key));
      return;
    }
    final date = await pickCompletionDate(context, workName: item.trim());
    if (date == null || !mounted) return;
    setState(() {
      _workItems.removeWhere((entry) => entry.name.toLowerCase() == key);
      final previous = _previousWorkItem(item.trim());
      _workItems.add(ProjectWorkItem(name: item.trim(), deadline: date, completed: previous?.completed ?? false));
    });
  }

  Future<void> _addCustomWorkItem() async {
    final text = _customWork.text.trim();
    if (text.length < 2) return;
    if (_workItems.any((item) => item.name.toLowerCase() == text.toLowerCase())) {
      _customWork.clear();
      return;
    }
    final date = await pickCompletionDate(context, workName: text);
    if (date == null || !mounted) return;
    setState(() {
      final previous = _previousWorkItem(text);
      _workItems.add(ProjectWorkItem(name: text, deadline: date, completed: previous?.completed ?? false));
      _customWork.clear();
    });
  }

  ProjectWorkItem? _previousWorkItem(String name) {
    final key = name.trim().toLowerCase();
    for (final item in widget.project?.workItems ?? const <ProjectWorkItem>[]) {
      if (item.name.toLowerCase() == key) return item;
    }
    return null;
  }

  void _removeWorkItem(String item) {
    final key = item.trim().toLowerCase();
    setState(() => _workItems.removeWhere((entry) => entry.name.toLowerCase() == key));
  }

  bool _hasWorkItem(String item) {
    return _workItems.any((entry) => entry.name.toLowerCase() == item.toLowerCase());
  }

  String _labelFor(String item) {
    for (final entry in _workItems) {
      if (entry.name.toLowerCase() == item.toLowerCase() && entry.deadline != null) {
        return '$item · ${entry.deadlineLabel}';
      }
    }
    return item;
  }

  Future<void> _pickDocuments() async {
    if (_saving) return;
    try {
      final picked = await pickProjectDocuments(context);
      if (picked == null || !mounted) return;
      setState(() => _documents.addAll(picked.files));
      if (picked.warning != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(picked.warning!)));
      }
    } on AuthFailure catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final user = SessionScope.maybeOf(context)?.user;
    if (user == null || !user.canManageProjects) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_isEditing ? 'Only an admin or accounts manager can edit projects.' : 'Only an admin or accounts manager can add projects.')),
      );
      return;
    }
    final agreement = _agreementAmount();
    if (agreement == null) return;
    final name = _name.text.trim();
    final editing = widget.project;
    setState(() => _saving = true);
    final project = SampleProject(
      id: editing?.id ?? _newId(),
      name: name,
      client: _client.text.trim(),
      clientPhone: _phone.text.trim().isEmpty ? '—' : _phone.text.trim(),
      location: _location.text.trim().isEmpty ? '—' : _location.text.trim(),
      status: statusForCompletedWork(_status, _workItems),
      startedOn: DateFormat('d MMM yyyy').format(_startedOn),
      agreement: formatInr(agreement),
      received: editing?.received ?? formatInr(0),
      paid: editing?.paid ?? formatInr(0),
      balance: editing?.balance ?? formatInr(0),
      notes: _notes.text.trim(),
      nextVisit: _nextVisit,
      workItems: List<ProjectWorkItem>.of(_workItems),
      documents: editing?.documents ?? const [],
      entries: editing?.entries ?? const [],
      dues: editing?.dues ?? const [],
    );
    if (editing == null) addProject(project);
    final session = SessionScope.maybeOf(context);
    var saved = false;
    try {
      if (session != null && session.isAuthenticated) {
        if (editing == null) {
          await session.saveProject(project);
        } else {
          await session.updateProject(project);
        }
        saved = true;
        if (_documents.isNotEmpty) {
          await session.attachProjectDocuments(project: project, files: List.of(_documents));
        }
      } else if (_documents.isNotEmpty) {
        throw const AuthFailure('Sign in to upload documents.');
      } else if (editing != null) {
        replaceProject(project);
      }
    } on AuthFailure catch (error) {
      if (editing == null && !saved) deleteProject(project.id);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      if (saved) Navigator.pop(context);
      messenger.showSnackBar(
        SnackBar(content: Text(saved ? '$name was saved. ${error.message}' : error.message)),
      );
      if (!saved && mounted) setState(() => _saving = false);
      return;
    }
    if (!mounted) return;
    final navigator = Navigator.of(context);
    final overlayContext = navigator.overlay?.context;
    navigator.pop();
    if (overlayContext == null || !overlayContext.mounted) return;
    await showDialog<void>(
      context: overlayContext,
      builder: (context) => AlertDialog(
        title: Text(editing == null ? 'Congratulations' : 'Saved'),
        content: Text(
          editing == null ? '$name has been saved and is ready in your project list.' : 'Changes to $name have been saved.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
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
              Text(_isEditing ? 'Edit project' : 'Add project', style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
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
              const SizedBox(height: 8),
              Text(
                'Project ID  ${_isEditing ? displayProjectId(widget.project!.id) : _newId()}',
                style: const TextStyle(color: AppColors.blue, fontWeight: FontWeight.w800, letterSpacing: 0.4),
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
              InkWell(
                onTap: _saving ? null : _pickNextVisit,
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'Next visit'),
                  child: Text(
                    _nextVisit == null ? 'Choose the next site visit' : DateFormat('d MMM yyyy').format(_nextVisit!),
                    style: TextStyle(color: _nextVisit == null ? AppColors.placeholder : AppColors.ink),
                  ),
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
              const Text('Work items', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              const SizedBox(height: 4),
              const Text(
                'Tap each work item and choose the date it should be completed. You can add any other item.',
                style: TextStyle(color: AppColors.muted, fontSize: 13, height: 1.35),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final item in suggestedWorkItems)
                    FilterChip(
                      label: Text(_labelFor(item)),
                      selected: _hasWorkItem(item),
                      onSelected: _saving ? null : (selected) => _toggleWorkItem(item, selected),
                    ),
                  for (final item in _workItems.where((item) => !suggestedWorkItems.any((suggested) => suggested.toLowerCase() == item.name.toLowerCase())))
                    InputChip(
                      label: Text(item.line),
                      onDeleted: _saving ? null : () => _removeWorkItem(item.name),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _customWork,
                      enabled: !_saving,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _addCustomWorkItem(),
                      decoration: const InputDecoration(hintText: 'Add another item'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    tooltip: 'Add item',
                    onPressed: _saving ? null : _addCustomWorkItem,
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              const Text('Documents', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              const SizedBox(height: 4),
              const Text(
                'Upload the plan, estimate, and any other file for this building. PDF, photo, Word, or Excel, up to 15 MB each.',
                style: TextStyle(color: AppColors.muted, fontSize: 13, height: 1.35),
              ),
              const SizedBox(height: 10),
              if (_documents.isEmpty)
                const Text('No documents selected yet.', style: TextStyle(color: AppColors.muted, fontSize: 13))
              else
                for (var index = 0; index < _documents.length; index++)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.description_outlined, color: AppColors.blue),
                    title: Text(_documents[index].fileName, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text('${_documents[index].kind}  •  ${formatFileSize(_documents[index].bytes.length)}'),
                    trailing: IconButton(
                      tooltip: 'Remove document',
                      onPressed: _saving ? null : () => setState(() => _documents.removeAt(index)),
                      icon: const Icon(Icons.close),
                    ),
                  ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _saving ? null : _pickDocuments,
                icon: const Icon(Icons.upload_file_outlined),
                label: const Text('Upload document'),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  if (_isEditing) ...[
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: OutlinedButton(
                          onPressed: _saving ? null : () => Navigator.pop(context),
                          child: const Text('Cancel'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: FilledButton(
                        onPressed: _saving ? null : _save,
                        child: _saving
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : Text(_isEditing ? 'Save changes' : 'Save project'),
                      ),
                    ),
                  ),
                ],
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

  String _newId() {
    return newProjectId(
      now: _openedOn,
      taken: activeProjects.value.map((project) => project.id),
    );
  }
}

DateTime _readStartedOn(String value) {
  try {
    return DateFormat('d MMM yyyy').parseLoose(value);
  } catch (_) {
    return DateTime.now();
  }
}
