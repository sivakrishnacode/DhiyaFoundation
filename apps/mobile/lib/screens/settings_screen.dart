import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/models.dart';
import '../core/notifications.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import '../core/validators.dart';
import '../widgets/common.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Settings')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Panel(
          child: ListTile(
            leading: const Icon(Icons.notifications_outlined, color: AppColors.brand),
            title: const Text('Reminders', style: TextStyle(fontWeight: FontWeight.w600)),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (ref.watch(dashboardProvider).value case final d? when d.overdue > 0) Tag('${d.overdue} overdue', AppColors.debit, AppColors.debitSoft),
                const Icon(Icons.chevron_right, color: AppColors.muted),
              ],
            ),
            onTap: () => context.push('/reminders'),
          ),
        ),
        const SizedBox(height: 16),
        Panel(
          padding: const EdgeInsets.all(16),
          child: AsyncView(ref.watch(profileProvider), builder: (p) => _BusinessForm(p)),
        ),
        const SizedBox(height: 16),
        const Panel(padding: EdgeInsets.all(16), child: PasswordForm()),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          icon: const Icon(Icons.logout),
          label: const Text('Sign out'),
          onPressed: () async {
            await ReminderNotifications.instance.clear();
            await Supabase.instance.client.auth.signOut(scope: SignOutScope.local);
          },
        ),
      ],
    ),
  );
}

class PasswordForm extends ConsumerStatefulWidget {
  const PasswordForm({super.key});
  @override
  ConsumerState<PasswordForm> createState() => _PasswordFormState();
}

class _PasswordFormState extends ConsumerState<PasswordForm> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController(), _next = TextEditingController(), _confirm = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_current, _next, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final ok = await runWrite(context, ref, (api) => api.changePassword(_current.text, _next.text), done: 'Password changed');
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) _form.currentState!.reset();
  }

  @override
  Widget build(BuildContext context) => Form(
    key: _form,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Change password', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        const SizedBox(height: 14),
        for (final (label, controller, validator) in [
          ('Current password', _current, (String? v) => Validate.required(v, 'Enter your current password')),
          ('New password', _next, Validate.password),
          ('Confirm new password', _confirm, (String? v) => v == _next.text ? null : 'The passwords do not match'),
        ])
          LabeledField(
            label,
            child: TextFormField(controller: controller, obscureText: true, autocorrect: false, enableSuggestions: false, validator: validator),
          ),
        SubmitButton(label: 'Change password', busy: _busy, onPressed: _save),
      ],
    ),
  );
}

class _BusinessForm extends ConsumerStatefulWidget {
  const _BusinessForm(this.profile);
  final Profile profile;
  @override
  ConsumerState<_BusinessForm> createState() => _BusinessFormState();
}

class _BusinessFormState extends ConsumerState<_BusinessForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.profile.businessName);
  late final _phone = TextEditingController(text: widget.profile.phone);
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final phone = Validate.cleanMobile(_phone.text);
    await runWrite(context, ref, (api) => api.updateProfile(_name.text.trim(), phone.isEmpty ? null : phone), done: 'Business details saved');
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Form(
    key: _form,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Business details', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        const SizedBox(height: 14),
        LabeledField(
          'Business name',
          child: TextFormField(
            controller: _name,
            maxLength: 80,
            decoration: const InputDecoration(counterText: '', helperText: 'Shown on statements and reminders'),
            validator: (v) => Validate.required(v, 'Enter your business name'),
          ),
        ),
        LabeledField(
          'Business phone (optional)',
          child: TextFormField(controller: _phone, keyboardType: TextInputType.phone, validator: Validate.optionalMobile),
        ),
        SubmitButton(label: 'Save', busy: _busy, onPressed: _save),
      ],
    ),
  );
}
