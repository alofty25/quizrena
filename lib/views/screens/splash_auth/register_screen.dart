import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/core/validators/auth_validators.dart';
import 'package:quizrena/data/repositories/profile_repository.dart';
import 'package:quizrena/routes/app_routes.dart';
import 'package:quizrena/viewmodels/auth_session_viewmodel.dart';
import 'package:quizrena/views/screens/home/home_screen.dart';
import 'package:quizrena/views/widgets/auth_layout.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nicknameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _hidePassword = true;
  bool _busy = false;

  // Kept in the Firebase account, so it is still there after a restart.
  // The account already exists here, so a failure must not stop the player.
  Future<void> _saveNickname(User? user, String nickname) async {
    if (user == null || nickname.isEmpty) return;
    try {
      await user.updateDisplayName(nickname);
    } on FirebaseException catch (e) {
      debugPrint('Could not save the nickname: ${e.code}');
    }
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final ProfileRepository profiles = Provider.of<ProfileRepository>(
        context,
        listen: false,
      );
      final String nickname = _nicknameController.text.trim().toLowerCase();
      final User user =
          (await FirebaseAuth.instance.createUserWithEmailAndPassword(
            email: _emailController.text.trim(),
            password: _passwordController.text,
          )).user!;

      try {
        await profiles.createProfile(uid: user.uid, nickname: nickname);
      } on NicknameTakenException {
        await user.delete();
        rethrow;
      }

      await _saveNickname(user, nickname);
      if (!mounted) return;
      final AuthSessionViewModel? authSession =
          Provider.of<AuthSessionViewModel?>(context, listen: false);
      authSession?.markAuthenticated(
        userId: user.uid,
        displayName: nickname,
        nickname: nickname,
      );
      final NavigatorState navigator = Navigator.of(context);
      final bool hasNamedRoutes =
          context
              .findAncestorWidgetOfExactType<MaterialApp>()
              ?.onGenerateRoute !=
          null;
      if (hasNamedRoutes) {
        navigator.pushNamedAndRemoveUntil<void>(
          AppRoutes.home,
          (Route<dynamic> _) => false,
        );
      } else {
        navigator.pop();
        navigator.pushReplacement(
          MaterialPageRoute<void>(builder: (context) => const HomeScreen()),
        );
      }
    } on NicknameTakenException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('That nickname is already taken.')),
        );
      }
    } on FirebaseException catch (e) {
      debugPrint('Registration error: ${e.code} — ${e.message}');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message ?? 'Something went wrong')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _nicknameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      title: 'Create your account',
      showBack: true,
      form: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _nicknameController,
              validator: AuthValidators.validateNickname,
              decoration: const InputDecoration(
                labelText: 'Nickname',
                prefixIcon: Icon(Icons.person),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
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
            const SizedBox(height: AppSpacing.md),
            TextFormField(
              controller: _confirmController,
              obscureText: _hidePassword,
              decoration: const InputDecoration(
                labelText: 'Confirm password',
                prefixIcon: Icon(Icons.lock_outline),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            ElevatedButton(
              onPressed: _busy ? null : _register,
              child: _busy
                  ? const CircularProgressIndicator()
                  : const Text('Register'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context), // back to Login
              child: const Text('Already have an account? Log in'),
            ),
          ],
        ),
      ),
    );
  }
}
