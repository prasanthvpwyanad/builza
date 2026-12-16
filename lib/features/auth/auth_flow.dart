import 'package:flutter/material.dart';

import '../../core/session/session_controller.dart';
import '../customers/join_customer_screen.dart';
import 'login_screen.dart';
import 'register_company_screen.dart';

enum AuthPage { signIn, register, joinCustomer }

class AuthFlow extends StatefulWidget {
  const AuthFlow({
    super.key,
    this.session,
    this.onPreviewSignedIn,
  });

  final SessionController? session;
  final VoidCallback? onPreviewSignedIn;

  @override
  State<AuthFlow> createState() => _AuthFlowState();
}

class _AuthFlowState extends State<AuthFlow> {
  AuthPage _page = AuthPage.signIn;

  @override
  Widget build(BuildContext context) {
    return switch (_page) {
      AuthPage.signIn => LoginScreen(
          session: widget.session,
          onPreviewSignedIn: widget.onPreviewSignedIn,
          onRegister: () => setState(() => _page = AuthPage.register),
          onJoinCustomer: () => setState(() => _page = AuthPage.joinCustomer),
        ),
      AuthPage.register => RegisterCompanyScreen(
          session: widget.session,
          onBackToLogin: () => setState(() => _page = AuthPage.signIn),
        ),
      AuthPage.joinCustomer => JoinCustomerScreen(
          session: widget.session,
          onBack: () => setState(() => _page = AuthPage.signIn),
        ),
    };
  }
}
