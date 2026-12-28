import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api.dart';
import '../core/config.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import '../core/validators.dart';
import '../widgets/common.dart';

enum _Mode { signIn, signUp }

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});
  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

const _web = Config.webUrl;

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _business = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  var _mode = _Mode.signIn;
  bool _busy = false;
  String? _error, _notice;

  @override
  void dispose() {
    _business.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = _notice = null;
    });
    final auth = ref.read(apiProvider).db.auth;
    final email = _email.text.trim();
    try {
      switch (_mode) {
        case _Mode.signIn:
          await auth.signInWithPassword(email: email, password: _password.text);
        case _Mode.signUp:
          final res = await auth.signUp(
            email: email,
            password: _password.text,
            data: {'business_name': _business.text.trim()},
            emailRedirectTo: _web.isEmpty ? null : '$_web/login',
          );
          if (res.session == null) _notice = 'Check your email and open the link, then sign in here.';
      }
    } catch (e) {
      _error = friendlyError(e);
    }
    if (mounted) setState(() => _busy = false);
  }

  void _switch(_Mode mode) => setState(() {
    _mode = mode;
    _error = _notice = null;
  });

  @override
  Widget build(BuildContext context) {
    final (title, action) = switch (_mode) {
      _Mode.signIn => ('Sign in', 'Sign in'),
      _Mode.signUp => ('Create your account', 'Create account'),
    };
    return Scaffold(
      backgroundColor: AppColors.brandDeep,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 28, 24, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.all(Radius.circular(12))),
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      child: Image(
                        image: AssetImage('assets/logo.png'),
                        width: 132,
                        semanticLabel: 'Dhiya Foundation Private Limited',
                      ),
                    ),
                  ),
                  SizedBox(height: 14),
                  Text(
                    'Know who owes you, how much, and since when.',
                    style: TextStyle(color: Colors.white, fontSize: 26, height: 1.25, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  color: AppColors.canvas,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: AutofillGroup(
                        child: Form(
                          key: _form,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
                              const SizedBox(height: 20),
                              if (_mode == _Mode.signUp)
                                LabeledField(
                                  'Business name',
                                  child: TextFormField(
                                    controller: _business,
                                    maxLength: 80,
                                    decoration: const InputDecoration(counterText: ''),
                                    textInputAction: TextInputAction.next,
                                    validator: (v) => Validate.required(v, 'Enter your business name'),
                                  ),
                                ),
                              LabeledField(
                                'Email',
                                child: TextFormField(
                                  controller: _email,
                                  keyboardType: TextInputType.emailAddress,
                                  autofillHints: const [AutofillHints.email],
                                  autocorrect: false,
                                  textInputAction: TextInputAction.next,
                                  validator: Validate.email,
                                ),
                              ),
                              LabeledField(
                                  'Password',
                                  child: TextFormField(
                                    controller: _password,
                                    obscureText: true,
                                    autofillHints: [_mode == _Mode.signIn ? AutofillHints.password : AutofillHints.newPassword],
                                    onFieldSubmitted: (_) => _submit(),
                                    validator: _mode == _Mode.signIn
                                        ? (v) => Validate.required(v, 'Enter your password')
                                        : Validate.password,
                                  ),
                                ),
                              if (_error ?? _notice case final message?)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 14),
                                  child: Semantics(
                                    liveRegion: true,
                                    child: Text(message, style: TextStyle(color: _error != null ? AppColors.debit : AppColors.credit)),
                                  ),
                                ),
                              SubmitButton(label: action, busy: _busy, onPressed: _submit),
                              const SizedBox(height: 8),
                              if (_mode == _Mode.signIn)
                                Wrap(
                                  alignment: WrapAlignment.spaceBetween,
                                  children: [
                                    TextButton(onPressed: () => _switch(_Mode.signUp), child: const Text('Create an account')),
                                    if (_web.isNotEmpty)
                                      TextButton(
                                        // The reset link must be opened where it was requested, so the
                                        // whole reset happens on the web page.
                                        onPressed: () => launchUrl(Uri.parse('$_web/forgot'), mode: LaunchMode.externalApplication),
                                        child: const Text('Forgot password?'),
                                      ),
                                  ],
                                )
                              else
                                TextButton(onPressed: () => _switch(_Mode.signIn), child: const Text('Back to sign in')),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
