import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:quizrena/views/screens/home/home_screen.dart';

import '../../../core/validators/auth_validators.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isLogin = true;
  bool _busy = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isLogin ? 'Login' : 'Signup')),
      body: Form(
        key: _formKey,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            spacing: 16,
            children: [
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email'),
                validator: AuthValidators.validateEmail,
              ),
              TextFormField(
                controller: _passwordController,
                keyboardType: TextInputType.visiblePassword,
                decoration: const InputDecoration(labelText: 'Password'),
                validator: AuthValidators.validatePassword,
              ),

              OutlinedButton(
                onPressed: _busy
                    ? null
                    : () {
                        if (context.mounted) {
                          setState(() => _isLogin = !_isLogin);
                        }
                      },
                child: Text(
                  _isLogin
                      ? 'First time playing? Signup'
                      : 'Already have an account? Login',
                ),
              ),

              FilledButton(
                onPressed: _busy
                    ? null
                    : () async {
                        final isValid = _formKey.currentState!.validate();
                        if (!isValid) {
                          return;
                        }
                        setState(() {
                          _busy = true;
                        });
                        try {
                          if (_isLogin) {
                            await FirebaseAuth.instance
                                .signInWithEmailAndPassword(
                                  email: _emailController.text.trim(),
                                  password: _passwordController.text,
                                );
                          } else {
                            await FirebaseAuth.instance
                                .createUserWithEmailAndPassword(
                                  email: _emailController.text.trim(),
                                  password: _passwordController.text,
                                );
                          }

                          if (!context.mounted) return;

                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const HomeScreen(),
                            ),
                          );
                        } on FirebaseAuthException catch (e) {
                          debugPrint(
                            'Firebase Auth error: ${e.code} — ${e.message}',
                          );
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  e.message ?? 'Something went wrong',
                                ),
                              ),
                            );
                          }
                        } finally {
                          if (context.mounted) {
                            setState(() {
                              setState(() {
                                _busy = false;
                              });
                            });
                          }
                        }
                      },
                child: _busy
                    ? const CircularProgressIndicator()
                    : Text('Submit'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
