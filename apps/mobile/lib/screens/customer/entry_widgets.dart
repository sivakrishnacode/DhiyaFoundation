import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/api.dart';
import '../../core/files.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/validators.dart';
import '../../widgets/common.dart';
import '../attachment_widgets.dart';
import 'audit_list.dart';

class EntryForm extends ConsumerStatefulWidget {
  const EntryForm({super.key, required this.customerId, required this.isCredit, this.entry});
  final String customerId;
  final bool isCredit;
  final LedgerEntry? entry;
  @override
  ConsumerState<EntryForm> createState() => _EntryFormState();
}

class _EntryFormState extends ConsumerState<EntryForm> with SheetForm {
  // One id per open form: a double tap or retry cannot create a second entry.
  final _requestId = const Uuid().v4();
  late final _amount = TextEditingController(
    text: switch (widget.entry?.amount) {
      null => '',
      final a => a == a.roundToDouble() ? a.toStringAsFixed(0) : a.toStringAsFixed(2),
    },
  );
  late final _notes = TextEditingController(text: widget.entry?.notes);
  late DateTime _at = widget.entry?.occurredAt ?? DateTime.now();
  late bool _isCredit = widget.isCredit;
  final _files = <PickedFile>[];

  // Set once the entry is saved, so a retry after a failed upload edits it instead.
  late String? _savedId = widget.entry?.id;

  @override
  void dispose() {
    _amount.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _save() {
    final values = {
      'type': _isCredit ? 'credit' : 'debit',
      // Sent as text so the amount never passes through floating point.
      'amount': Validate.cleanAmount(_amount.text),
      'occurred_at': _at.toUtc().toIso8601String(),
      'notes': _notes.text.trim(),
    };
    submit<void>((api) async {
      if (_savedId case final id?) {
        await api.updateEntry(id, values);
      } else {
        final revision = ref.read(revisionProvider.notifier);
        _savedId = await api.createEntry({...values, 'customer_id': widget.customerId, 'source': 'entry'}, _requestId);
        revision.bump();
      }
      for (final f in [..._files]) {
        await api.uploadAttachment(widget.customerId, f, entryId: _savedId);
        _files.remove(f);
      }
    }, done: widget.entry != null ? 'Changes saved' : 'Entry saved');
  }

  @override
  Widget build(BuildContext context) => Form(
    key: formKey,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Payments recorded earlier always stay a credit.
        if (widget.entry != null && !widget.entry!.isPayment)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: false, label: Text('Debit')),
                ButtonSegment(value: true, label: Text('Credit')),
              ],
              selected: {_isCredit},
              onSelectionChanged: (v) => setState(() => _isCredit = v.first),
            ),
          ),
        LabeledField(
          'Amount',
          child: TextFormField(
            controller: _amount,
            autofocus: widget.entry == null,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600, fontFeatures: tabularFigures),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(prefixText: '₹ '),
            validator: Validate.amount,
          ),
        ),
        LabeledField('Date and time', child: DateTimeField(value: _at, onChanged: (v) => setState(() => _at = v))),
        FileField(_files, enabled: !saving, onChanged: () => setState(() {})),
        LabeledField(
          'Description (optional)',
          child: TextFormField(controller: _notes, maxLength: 500, minLines: 1, maxLines: 3, decoration: const InputDecoration(counterText: '')),
        ),
        saveButton(
          widget.entry != null ? 'Save changes' : 'Save entry',
          _save,
          color: widget.entry != null
              ? null
              : _isCredit
              ? AppColors.credit
              : AppColors.debit,
        ),
      ],
    ),
  );
}

Future<void> openEntry(BuildContext context, LedgerEntry e) => showForm<void>(
  context,
  title: e.isPayment
      ? 'Payment received'
      : e.isCredit
      ? 'Credit entry'
      : 'Debit entry',
  child: _EntryDetails(e, host: context),
);

/// The two registration names of a loan, saved with their own button.
class _RegistrationNames extends ConsumerStatefulWidget {
  const _RegistrationNames(this.entry);
  final LedgerEntry entry;
  @override
  ConsumerState<_RegistrationNames> createState() => _RegistrationNamesState();
}

class _RegistrationNamesState extends ConsumerState<_RegistrationNames> {
  late final _one = TextEditingController(text: widget.entry.registrationName1);
  late final _two = TextEditingController(text: widget.entry.registrationName2);
  bool _busy = false, _failed = false;

  /// Shown here, because a snack bar would be hidden behind the open sheet.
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
      await ref.read(apiProvider).updateEntry(widget.entry.id, {
        'registration_name_1': _one.text.trim(),
        'registration_name_2': _two.text.trim(),
      });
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

class _EntryDetails extends ConsumerWidget {
  const _EntryDetails(this.e, {required this.host});
  final LedgerEntry e;

  /// The screen under this sheet, used after the sheet closes.
  final BuildContext host;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Money(e.amount, size: 32, color: e.isCredit ? AppColors.credit : AppColors.debit),
      const SizedBox(height: 10),
      for (final (label, value) in [
        ('Date and time', formatDateTime(e.occurredAt)),
        // Only credits recorded before these fields were removed show them. Loans have registration details instead.
        if (e.isCredit && e.mode != null) ('Payment mode', e.mode!.label),
        if (e.isCredit && e.reference != null) ('Reference / UTR', e.reference!),
        ('Description', e.notes.isEmpty ? '-' : e.notes),
        ('Balance after', formatMoney(e.runningBalance)),
      ]) ...[
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 11),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(color: AppColors.muted)),
              const SizedBox(width: 16),
              Expanded(child: Text(value, textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w500))),
            ],
          ),
        ),
        const Divider(),
      ],
      const SizedBox(height: 14),
      if (!e.isCredit) ...[
        const Text('Registration', style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        _RegistrationNames(e),
        AttachmentsPanel(e.customerId, entryId: e.id, kind: AttachmentKind.registration),
        const Divider(),
        const SizedBox(height: 14),
        const Text('Register value', style: TextStyle(fontWeight: FontWeight.w600)),
        AttachmentsPanel(e.customerId, entryId: e.id, kind: AttachmentKind.registerValue),
        const Divider(),
        const SizedBox(height: 14),
      ],
      const Text('Photos and PDFs', style: TextStyle(fontWeight: FontWeight.w600)),
      AttachmentsPanel(e.customerId, entryId: e.id),
      const Divider(),
      if (ref.watch(entryAuditProvider(e.id)).value case final items? when items.isNotEmpty)
        ExpansionTile(
          title: const Text('Change history'),
          tilePadding: EdgeInsets.zero,
          shape: const Border(),
          children: [AuditList(items)],
        ),
      const SizedBox(height: 16),
      Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: AppColors.debit),
              icon: const Icon(Icons.delete_outline, size: 18),
              label: const Text('Delete'),
              onPressed: () async {
                final ok = await confirmDelete(
                  context,
                  title: 'Delete this entry?',
                  body: '${formatMoney(e.amount)} on ${formatDateTime(e.occurredAt)} will be removed and the balance recalculated.',
                );
                if (!ok || !context.mounted) return;
                final navigator = Navigator.of(context);
                await runWrite(context, ref, (api) => api.deleteEntry(e.id), done: 'Entry deleted');
                navigator.pop();
              },
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton.icon(
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Edit'),
              onPressed: () {
                Navigator.pop(context);
                if (!host.mounted) return;
                showForm<void>(
                  host,
                  title: e.isPayment ? 'Edit payment' : 'Edit entry',
                  child: EntryForm(
                    customerId: e.customerId,
                    entry: e,
                    isCredit: e.isCredit,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    ],
  );
}
