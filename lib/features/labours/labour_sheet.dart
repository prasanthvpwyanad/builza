import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/session/session_scope.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/auth_errors.dart';
import '../../core/widgets/result_alert.dart';
import '../../data/models/permanent_labour.dart';

Future<void> showLabourSheet(BuildContext context, {PermanentLabour? labour}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => LabourSheet(labour: labour),
  );
}

class LabourSheet extends StatefulWidget {
  const LabourSheet({super.key, this.labour});

  final PermanentLabour? labour;

  @override
  State<LabourSheet> createState() => _LabourSheetState();
}

class _LabourSheetState extends State<LabourSheet> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _mobile = TextEditingController();
  final _address = TextEditingController();
  bool _saving = false;

  bool get _isEditing => widget.labour != null;

  @override
  void initState() {
    super.initState();
    final labour = widget.labour;
    if (labour != null) {
      _name.text = labour.name;
      _mobile.text = labour.mobile;
      _address.text = labour.address;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _mobile.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final session = SessionScope.maybeOf(context);
    if (session == null || !session.isAuthenticated) {
      await showResultAlert(context, 'Sign in to save permanent labours.');
      return;
    }
    setState(() => _saving = true);
    try {
      if (_isEditing) {
        await session.updatePermanentLabour(
          labourId: widget.labour!.id,
          name: _name.text,
          mobile: _mobile.text,
          address: _address.text,
        );
      } else {
        await session.addPermanentLabour(
          name: _name.text,
          mobile: _mobile.text,
          address: _address.text,
        );
      }
      if (!mounted) return;
      final navigator = Navigator.of(context);
      navigator.pop();
      await showSavedAlert(navigator.context, _isEditing ? 'Labour updated.' : 'Labour saved.');
    } on AuthFailure catch (error) {
      if (!mounted) return;
      await showResultAlert(context, error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final labour = widget.labour;
    final session = SessionScope.maybeOf(context);
    if (labour == null || session == null) return;
    setState(() => _saving = true);
    try {
      await session.deletePermanentLabour(labourId: labour.id);
      if (!mounted) return;
      final navigator = Navigator.of(context);
      navigator.pop();
      await showSavedAlert(navigator.context, 'Labour removed.');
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
      padding: EdgeInsets.fromLTRB(20, 8, 20, MediaQuery.of(context).viewInsets.bottom + 24),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_isEditing ? 'Edit labour' : 'Add permanent labour', style: AppType.sheet),
              const SizedBox(height: 16),
              TextFormField(
                controller: _name,
                enabled: !_saving,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Labour name'),
                validator: (value) => (value == null || value.trim().length < 2) ? 'Enter the labour name' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _mobile,
                enabled: !_saving,
                keyboardType: TextInputType.phone,
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9+\s-]'))],
                decoration: const InputDecoration(labelText: 'Mobile number'),
                validator: (value) => digitsOnly(value ?? '').length < 8 ? 'Enter the mobile number' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _address,
                enabled: !_saving,
                textCapitalization: TextCapitalization.sentences,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Address'),
                validator: (value) => (value == null || value.trim().length < 3) ? 'Enter the address' : null,
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _saving ? null : _save,
                  child: Text(_saving ? 'Saving...' : 'Save'),
                ),
              ),
              if (_isEditing) ...[
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _saving ? null : _delete,
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Remove labour'),
                    style: OutlinedButton.styleFrom(foregroundColor: AppColors.red),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
