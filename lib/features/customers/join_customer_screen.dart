import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/session/session_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/auth_errors.dart';
import '../../core/utils/validators.dart';
import '../auth/widgets/auth_split.dart';
import '../auth/widgets/auth_widgets.dart';

class JoinCustomerScreen extends StatefulWidget {
  const JoinCustomerScreen({super.key, this.session, required this.onBack});

  final SessionController? session;
  final VoidCallback onBack;

  @override
  State<JoinCustomerScreen> createState() => _JoinCustomerScreenState();
}

class _JoinCustomerScreenState extends State<JoinCustomerScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _code = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final session = widget.session;
    if (session == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Connect Firebase to join with a referral code.')),
      );
      return;
    }
    try {
      await session.joinAsCustomer(
        name: _name.text,
        email: _email.text,
        password: _password.text,
        code: _code.text,
      );
    } on AuthFailure catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = widget.session?.busy ?? false;
    return AuthSplit(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Join as a customer', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: AppColors.ink)),
            const SizedBox(height: 8),
            const Text(
              'Enter the referral code from your builder. You can see work status, documents, and site photos.',
              style: TextStyle(color: AppColors.muted, height: 1.4),
            ),
            const SizedBox(height: 24),
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              validator: validatePersonName,
              decoration: const InputDecoration(labelText: 'Your name'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              validator: validateEmail,
              decoration: const InputDecoration(labelText: 'Email', hintText: 'yourname@example.com'),
            ),
            const SizedBox(height: 12),
            PasswordField(controller: _password, validator: validatePassword, textInputAction: TextInputAction.next),
            const SizedBox(height: 12),
            TextFormField(
              controller: _code,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9-]'))],
              validator: validateInviteCode,
              decoration: const InputDecoration(labelText: 'Referral code', hintText: 'ABCD-2345'),
            ),
            const SizedBox(height: 20),
            AuthBusyButton(label: 'Join', busy: busy, onPressed: _submit),
            const SizedBox(height: 12),
            TextButton(onPressed: busy ? null : widget.onBack, child: const Text('Back to sign in')),
          ],
        ),
      ),
    );
  }
}
