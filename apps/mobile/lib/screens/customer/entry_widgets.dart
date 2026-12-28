import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/validators.dart';
import '../../widgets/common.dart';
import 'audit_list.dart';

enum EntryKind { debit, credit, payment }

class EntryForm extends ConsumerStatefulWidget {
  const EntryForm({super.key, required this.customerId, required this.kind, this.entry, this.pending = 0});
  final String customerId;
  final EntryKind kind;
  final LedgerEntry? entry;
  final double pending;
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
  late final _reference = TextEditingController(text: widget.entry?.reference);
  late final _notes = TextEditingController(text: widget.entry?.notes);
  late DateTime _at = widget.entry?.occurredAt ?? DateTime.now();
  late PaymentMode? _mode = widget.entry?.mode ?? (_isPayment ? PaymentMode.cash : null);
  late bool _isCredit = widget.entry?.isCredit ?? widget.kind != EntryKind.debit;
  bool get _isPayment => widget.kind == EntryKind.payment;

  @override
  void dispose() {
    _amount.dispose();
    _reference.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _save() {
    final reference = _reference.text.trim();
    final values = {
      'type': _isCredit ? 'credit' : 'debit',
      // Sent as text so the amount never passes through floating point.
      'amount': Validate.cleanAmount(_amount.text),
      'occurred_at': _at.toUtc().toIso8601String(),
      'payment_mode': _mode?.value,
      'reference': reference.isEmpty ? null : reference,
      'notes': _notes.text.trim(),
    };
    final existing = widget.entry;
    submit<void>(
      (api) => existing != null
          ? api.updateEntry(existing.id, values)
          : api.createEntry({...values, 'customer_id': widget.customerId, 'source': _isPayment ? 'payment' : 'entry'}, _requestId),
      done: existing != null
          ? 'Changes saved'
          : _isPayment
          ? 'Payment recorded'
          : 'Entry saved',
    );
  }

  @override
  Widget build(BuildContext context) => Form(
    key: formKey,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.entry != null && !_isPayment)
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
            decoration: InputDecoration(
              prefixText: '₹ ',
              helperText: _isPayment && widget.entry == null && widget.pending > 0 ? '${formatMoney(widget.pending)} is pending' : null,
            ),
            validator: Validate.amount,
          ),
        ),
        LabeledField('Date and time', child: DateTimeField(value: _at, onChanged: (v) => setState(() => _at = v))),
        LabeledField(
          _isPayment ? 'Payment mode' : 'Payment mode (optional)',
          child: Wrap(
            spacing: 8,
            children: [
              for (final m in PaymentMode.values)
                ChoiceChip(
                  label: Text(m.label),
                  selected: _mode == m,
                  backgroundColor: AppColors.canvas,
                  onSelected: (on) => setState(() => _mode = on || _isPayment ? m : null),
                ),
            ],
          ),
        ),
        if (_isPayment || widget.entry?.reference != null)
          LabeledField(
            'Reference / UTR number (optional)',
            child: TextFormField(controller: _reference, maxLength: 64, autocorrect: false, decoration: const InputDecoration(counterText: '')),
          ),
        LabeledField(
          _isPayment ? 'Payment notes (optional)' : 'Description (optional)',
          child: TextFormField(controller: _notes, maxLength: 500, minLines: 1, maxLines: 3, decoration: const InputDecoration(counterText: '')),
        ),
        saveButton(
          widget.entry != null
              ? 'Save changes'
              : _isPayment
              ? 'Record payment'
              : 'Save entry',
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
        ('Payment mode', e.mode?.label ?? '-'),
        ('Reference / UTR', e.reference ?? '-'),
        ('Notes', e.notes.isEmpty ? '-' : e.notes),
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
                    kind: e.isPayment
                        ? EntryKind.payment
                        : e.isCredit
                        ? EntryKind.credit
                        : EntryKind.debit,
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
