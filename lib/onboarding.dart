import 'package:flutter/material.dart';
import 'components.dart';
import 'flows.dart';
import 'preferences.dart';
import 'scope.dart';
import 'theme.dart';

/// Sign-up flow. Each new account receives an empty care circle.
class SignUpPage extends StatefulWidget {
  const SignUpPage({super.key});

  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _showPassword = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _createAccount() {
    if (!_formKey.currentState!.validate()) return;
    final error = StoreScope.of(context).signUp(
      name: _name.text,
      address: _email.text,
      password: _password.text,
    );
    if (error != null) {
      message(context, error);
      return;
    }
    // The app's root now shows the empty-account onboarding screen.
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MT.bg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 22, 24, 32),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Back to sign in',
                      icon: const Icon(Icons.arrow_back_ios_new_rounded,
                          color: MT.forest),
                      onPressed: () => Navigator.pop(context),
                    ),
                    const Spacer(),
                    const Wordmark(),
                  ],
                ),
                const SizedBox(height: 40),
                const PageTitle('Your care.\nYour space.'),
                const SizedBox(height: 15),
                const Text(
                  'A thoughtful space for your everyday care.',
                  style: TextStyle(color: MT.muted, fontSize: 14, height: 1.5),
                ),
                const SizedBox(height: 28),
                SageCard(
                  color: MT.sage,
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: [
                      const Icon(Icons.auto_awesome_outlined,
                          color: MT.forest, size: 28),
                      const SizedBox(width: 15),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: const [
                            Text('A clean start',
                                style: TextStyle(
                                    color: MT.forest,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15)),
                            SizedBox(height: 5),
                            Text('All your care routines, in one place.',
                                style: TextStyle(
                                    color: MT.muted, fontSize: 12)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 29),
                TextFormField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                      labelText: 'Your name', hintText: 'Enter your name'),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Please enter your name.'
                      : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                      labelText: 'Email address', hintText: 'you@example.com'),
                  validator: (value) =>
                      value == null ||
                              !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                                  .hasMatch(value.trim())
                          ? 'Enter a valid email address.'
                          : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _password,
                  obscureText: !_showPassword,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.newPassword],
                  decoration: InputDecoration(
                    labelText: 'Password',
                    hintText: 'At least 8 characters',
                    suffixIcon: IconButton(
                      tooltip: _showPassword ? 'Hide password' : 'Show password',
                      onPressed: () =>
                          setState(() => _showPassword = !_showPassword),
                      icon: Icon(_showPassword
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined),
                    ),
                  ),
                  validator: (value) => value == null || value.length < 8
                      ? 'Password must be at least 8 characters.'
                      : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _confirm,
                  obscureText: !_showPassword,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _createAccount(),
                  decoration: const InputDecoration(
                    labelText: 'Confirm password',
                    hintText: 'Re-enter your password',
                  ),
                  validator: (value) => value != _password.text
                      ? 'Passwords do not match.'
                      : null,
                ),
                const SizedBox(height: 29),
                GreenButton('Create my account',
                    icon: Icons.arrow_forward_rounded,
                    onPressed: _createAccount),
                const SizedBox(height: 17),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Already have an account? Sign in'),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A true blank account must create its first profile before the main
/// medication screens, which otherwise require a selected profile, are shown.
class EmptyAccountPage extends StatelessWidget {
  const EmptyAccountPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    return Scaffold(
      backgroundColor: MT.bg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Wordmark(),
              const SizedBox(height: 66),
              const PageTitle('A little care\nstarts here.'),
              const SizedBox(height: 17),
              Text(
                store.displayName.isEmpty ? 'Welcome!'
                  : 'Welcome, ${store.displayName.split(' ').first}!',
                style: const TextStyle(
                    fontSize: 17, fontWeight: FontWeight.w700,
                    color: MT.forest),
              ),
              const SizedBox(height: 14),
              const Text(
                'Start with someone you care about. Add their profile, '
                'then build a medication routine that works for them.',
                style: TextStyle(
                    fontSize: 14, height: 1.55, color: MT.muted),
              ),
              const SizedBox(height: 34),
              const SageCard(
                color: MT.sage,
                padding: EdgeInsets.symmetric(horizontal: 23, vertical: 31),
                child: Column(
                  children: [
                    Icon(Icons.people_outline_rounded,
                        size: 47, color: MT.forest),
                    SizedBox(height: 15),
                    Text('No profiles yet',
                        style: TextStyle(
                            color: MT.forest, fontSize: 20,
                            fontWeight: FontWeight.w800)),
                    SizedBox(height: 10),
                    Text('Add a person or pet to begin tracking medications.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: MT.muted, fontSize: 13)),
                  ],
                ),
              ),
              const SizedBox(height: 34),
              GreenButton(
                'Add a person',
                icon: Icons.person_add_alt_1_outlined,
                onPressed: () => openScreen(context, const PersonFormPage()),
              ),
              const SizedBox(height: 13),
              GreenButton(
                'Add a pet',
                light: true,
                icon: Icons.pets_outlined,
                onPressed: () => openScreen(context, const PetFormPage()),
              ),
              const SizedBox(height: 26),
              TextButton(
                onPressed: () => confirmSignOut(context),
                child: const Text('Sign out'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
