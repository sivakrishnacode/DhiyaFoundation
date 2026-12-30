import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';
import '../attachment_widgets.dart';
import '../customer_form.dart';
import 'audit_list.dart';

class DetailsTab extends ConsumerWidget {
  const DetailsTab(this.c, {super.key});
  final Customer c;

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final ok = await confirmDelete(
      context,
      title: 'Delete ${c.name}?',
      body: 'Their ledger, payments and reminders will be removed from your totals. You cannot undo this.',
    );
    if (!ok || !context.mounted) return;
    final navigator = Navigator.of(context);
    if (await runWrite(context, ref, (api) => api.deleteCustomer(c.id), done: 'Customer deleted')) navigator.pop();
  }

  static List<Widget> _rows(List<(String, String)> rows) => [
    for (final (label, value) in rows) ...[
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
            const SizedBox(height: 2),
            Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
          ],
        ),
      ),
      const Divider(),
    ],
  ];

  static Widget _heading(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
    child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600)),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ..._rows([('Customer name', c.name), ('Mobile number', c.mobile), ('Description', c.description.isEmpty ? 'Not added' : c.description)]),
            _heading('Registration'),
            Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 0), child: _RegistrationNames(c)),
            AttachmentsPanel(c.id, kind: AttachmentKind.registration, framed: false),
            const Divider(),
            _heading('Register value'),
            AttachmentsPanel(c.id, kind: AttachmentKind.registerValue, framed: false),
            const Divider(),
            ..._rows([('Customer ID', c.code), ('Date added', formatDate(c.addedOn))]),
            SwitchListTile(
              title: const Text('Active customer'),
              subtitle: const Text('Inactive customers keep their history.'),
              value: c.isActive,
              onChanged: (v) => runWrite(context, ref, (api) => api.updateCustomer(c.id, {'is_active': v}), done: v ? 'Marked active' : 'Marked inactive'),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Edit profile'),
              onPressed: () => showForm<String>(
                context,
                title: 'Edit customer',
                child: CustomerForm(customer: c),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: AppColors.debit),
              icon: const Icon(Icons.delete_outline, size: 18),
              label: const Text('Delete'),
              onPressed: () => _delete(context, ref),
            ),
          ),
        ],
      ),
      const SizedBox(height: 24),
      const Text('Photos and PDFs', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
      const SizedBox(height: 10),
      AttachmentsPanel(c.id),
      const SizedBox(height: 24),
      const Text('History', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
      const SizedBox(height: 10),
      Panel(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: AsyncView(ref.watch(customerAuditProvider(c.id)), builder: AuditList.new),
      ),
    ],
  );
}

/// The two registration names, saved with their own button.
class _RegistrationNames extends ConsumerStatefulWidget {
  const _RegistrationNames(this.customer);
  final Customer customer;
  @override
  ConsumerState<_RegistrationNames> createState() => _RegistrationNamesState();
}

class _RegistrationNamesState extends ConsumerState<_RegistrationNames> {
  late final _one = TextEditingController(text: widget.customer.registrationName1);
  late final _two = TextEditingController(text: widget.customer.registrationName2);
  bool _busy = false, _failed = false;

  String? _message;

  @override
  void dispose() {
    _one.dispose();
    _two.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    final revision = ref.read(revisionProvider.notifier);
    String message;
    var failed = false;
    try {
      await ref.read(apiProvider).updateCustomer(widget.customer.id, {'registration_name_1': _one.text.trim(), 'registration_name_2': _two.text.trim()});
      revision.bump();
      message = 'Names saved';
    } catch (e) {
      message = friendlyError(e);
      failed = true;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _failed = failed;
      _message = message;
    });
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (label, controller) in [('Name 1', _one), ('Name 2', _two)])
        LabeledField(
          label,
          child: TextField(
            controller: controller,
            maxLength: 100,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(counterText: ''),
          ),
        ),
      OutlinedButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Saving…' : 'Save names')),
      if (_message case final message?)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Semantics(
            liveRegion: true,
            child: Text(message, style: TextStyle(color: _failed ? AppColors.debit : AppColors.credit)),
          ),
        ),
      const SizedBox(height: 12),
    ],
  );
}
