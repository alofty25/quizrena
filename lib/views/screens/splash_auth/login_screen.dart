import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:quizrena/core/services/auth_session.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/core/validators/auth_validators.dart';
import 'package:quizrena/routes/app_routes.dart';
import 'package:quizrena/viewmodels/auth_session_viewmodel.dart';
import 'package:quizrena/views/screens/home/home_screen.dart';
import 'package:quizrena/views/screens/splash_auth/forgot_password_screen.dart';
import 'package:quizrena/views/screens/splash_auth/register_screen.dart';
import 'package:quizrena/views/widgets/auth_layout.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    this.redirectRoute,
    this.redirectArguments,
    this.showBack = false,
  });

  /// Optional guarded route to open immediately after a successful sign-in.
  final String? redirectRoute;
  final Object? redirectArguments;

  /// Shows a back button when opened from an existing screen (e.g., guest
  /// sign-in prompt).
  final bool showBack;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _hidePassword = true;
  bool _busy = false;

  bool get _hasNamedRoutes =>
      context.findAncestorWidgetOfExactType<MaterialApp>()?.onGenerateRoute !=
      null;

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final UserCredential credential = await FirebaseAuth.instance
          .signInWithEmailAndPassword(
            email: _emailController.text.trim(),
            password: _passwordController.text,
          );
      if (!mounted) return;
      final AuthSessionViewModel? authSession =
          Provider.of<AuthSessionViewModel?>(context, listen: false);
      authSession?.markAuthenticated(
        displayName:
            credential.user?.displayName ??
            credential.user?.email ??
            _emailController.text.trim(),
      );
      _navigateAfterAuth();
    } on FirebaseAuthException catch (e) {
      debugPrint('Firebase Auth error: ${e.code} — ${e.message}');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message ?? 'Something went wrong')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _navigateAfterAuth() {
    final NavigatorState navigator = Navigator.of(context);
    if (!_hasNamedRoutes) {
      navigator.pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
      );
      return;
    }

    navigator.pushNamedAndRemoveUntil<void>(
      AppRoutes.home,
      (Route<dynamic> _) => false,
    );

    final String? target = widget.redirectRoute;
    if (target != null &&
        target != AppRoutes.home &&
        target != AppRoutes.login &&
        target != AppRoutes.splash) {
      navigator.pushNamed<void>(target, arguments: widget.redirectArguments);
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // Guests must not keep an earlier login, Firebase remembers it otherwise
  Future<void> _continueAsGuest() async {
    try {
      await context.read<AuthSession?>()?.signOut();
    } catch (error) {
      debugPrint('Sign out failed: $error');
    }
    if (!mounted) return;

    final AuthSessionViewModel? authSession =
        Provider.of<AuthSessionViewModel?>(context, listen: false);
    authSession?.continueAsGuest();

    if (_hasNamedRoutes) {
      Navigator.of(context).pushNamedAndRemoveUntil<void>(
        AppRoutes.home,
        (Route<dynamic> _) => false,
      );
      return;
    }

    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
    );
  }

  void _openForgotPassword() {
    if (_hasNamedRoutes) {
      Navigator.of(context).pushNamed<void>(AppRoutes.forgotPassword);
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const ForgotPasswordScreen()),
    );
  }

  void _openRegister() {
    if (_hasNamedRoutes) {
      Navigator.of(context).pushNamed<void>(AppRoutes.register);
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const RegisterScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool canGoBack = widget.showBack && Navigator.of(context).canPop();

    return AuthLayout(
      title: 'Welcome back',
      showBack: canGoBack,
      form: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _emailController,
              validator: AuthValidators.validateEmail,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Email',
                prefixIcon: Icon(Icons.email),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TextFormField(
              controller: _passwordController,
              validator: AuthValidators.validatePassword,
              obscureText: _hidePassword,
              decoration: InputDecoration(
                labelText: 'Password',
                prefixIcon: const Icon(Icons.lock),
                suffixIcon: IconButton(
                  tooltip: 'Show or hide password',
                  onPressed: () {
                    setState(() {
                      _hidePassword = !_hidePassword;
                    });
                  },
                  icon: Icon(
                    _hidePassword ? Icons.visibility : Icons.visibility_off,
                  ),
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _openForgotPassword,
                child: const Text('Forgot password?'),
              ),
            ),
            ElevatedButton(
              onPressed: _busy ? null : _login,
              child: _busy
                  ? const CircularProgressIndicator()
                  : const Text('Log in'),
            ),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton(
              onPressed: _openRegister,
              child: const Text('Create an account'),
            ),
            TextButton(
              onPressed: _continueAsGuest,
              child: const Text('Continue as guest'),
            ),
          ],
        ),
      ),
    );
  }
}
