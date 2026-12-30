import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/format.dart';
import '../core/models.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import '../core/validators.dart';
import '../widgets/common.dart';
import 'share_table.dart';

/// Sanctioned loans. They are not linked to customers or the ledger.
class SanctionsScreen extends ConsumerWidget {
  const SanctionsScreen({super.key});

  void _form(BuildContext context, [Sanction? s]) => showForm<void>(
    context,
    title: s == null ? 'Add sanction' : 'Edit sanction',
    child: SanctionForm(sanction: s),
  );

  Future<void> _delete(BuildContext context, WidgetRef ref, Sanction s) async {
    final ok = await confirmDelete(
      context,
      title: 'Delete this sanction?',
      body: '${s.applicant}, ${formatMoney(s.amount)} will be deleted. You cannot undo this.',
    );
    if (!ok || !context.mounted) return;
    await runWrite(context, ref, (api) => api.deleteSanction(s.id), done: 'Sanction deleted');
  }

  static TableImage _table(List<Sanction> rows) => TableImage(
    title: 'Sanctions',
    columns: const ['No.', 'Date', 'Reference / HLC', 'Applicant', 'Co-applicant', 'Flat registration', 'Flat', 'Sanction amount', 'Disbursement'],
    amounts: 2,
    rows: [
      for (final (i, s) in rows.indexed)
        [
          '${i + 1}', formatDate(s.date), s.reference, s.applicant, s.coApplicant, s.registrationName, s.flat,
          formatMoney(s.amount), s.disbursement == null ? '' : formatMoney(s.disbursement!),
        ],
    ],
    total: [
      '', 'Total', '', '', '', '', '',
      formatMoney(sumAmounts(rows.map((s) => s.amount))), formatMoney(sumAmounts(rows.map((s) => s.disbursement ?? 0))),
    ],
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(
      title: const Text('Sanctions'),
      actions: [
        if (ref.watch(sanctionsProvider).value case final rows? when rows.isNotEmpty) ShareTableButton(_table(rows), file: 'sanctions'),
      ],
    ),
    floatingActionButton: FloatingActionButton.extended(
      heroTag: 'sanctions-add',
      onPressed: () => _form(context),
      icon: const Icon(Icons.add),
      label: const Text('Add sanction'),
    ),
    body: RefreshIndicator(
      onRefresh: () async {
        ref.read(revisionProvider.notifier).bump();
        await ref.read(sanctionsProvider.future);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
        children: [
          Panel(
            child: AsyncView(
              ref.watch(sanctionsProvider),
              builder: (rows) => rows.isEmpty
                  ? const EmptyState(icon: Icons.verified_outlined, title: 'No sanctions yet', body: 'Add a loan once the bank sanctions it.')
                  : Column(
                      children: [
                        for (final (i, s) in rows.indexed) ...[if (i > 0) const Divider(), _row(context, ref, s)],
                      ],
                    ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _row(BuildContext context, WidgetRef ref, Sanction s) {
    const muted = TextStyle(color: AppColors.muted);
    return InkWell(
      onTap: () => _form(context, s),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text([formatDate(s.date), s.reference, s.flat].where((v) => v.isNotEmpty).join(' · '), style: muted),
                  const SizedBox(height: 2),
                  Text(s.applicant, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  if (s.coApplicant.isNotEmpty) Text('Co-applicant: ${s.coApplicant}', style: muted),
                  if (s.registrationName.isNotEmpty) Text('Flat registration: ${s.registrationName}', style: muted),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 24,
                    runSpacing: 6,
                    children: [
                      for (final (label, amount) in [('Sanction', s.amount), ('Disbursement', s.disbursement)])
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(label, style: muted.copyWith(fontSize: 13)),
                            if (amount == null) const Text('-') else Money(amount),
                          ],
                        ),
                    ],
                  ),
                ],
              ),
            ),
            PopupMenuButton<VoidCallback>(
              tooltip: 'Options for ${s.applicant}',
              onSelected: (run) => run(),
              itemBuilder: (_) => [
                PopupMenuItem(value: () => _form(context, s), child: const Text('Edit')),
                PopupMenuItem(value: () => _delete(context, ref, s), child: const Text('Delete')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class SanctionForm extends ConsumerStatefulWidget {
  const SanctionForm({super.key, this.sanction});
  final Sanction? sanction;
  @override
  ConsumerState<SanctionForm> createState() => _SanctionFormState();
}

class _SanctionFormState extends ConsumerState<SanctionForm> with SheetForm {
  static String _plain(double? v) => v == null
      ? ''
      : v == v.roundToDouble()
      ? v.toStringAsFixed(0)
      : v.toStringAsFixed(2);

  late DateTime _date = widget.sanction?.date ?? today();
  late final _reference = TextEditingController(text: widget.sanction?.reference);
  late final _applicant = TextEditingController(text: widget.sanction?.applicant);
  late final _coApplicant = TextEditingController(text: widget.sanction?.coApplicant);
  late final _registration = TextEditingController(text: widget.sanction?.registrationName);
  late final _flat = TextEditingController(text: widget.sanction?.flat);
  late final _amount = TextEditingController(text: _plain(widget.sanction?.amount));
  late final _disbursement = TextEditingController(text: _plain(widget.sanction?.disbursement));

  @override
  void dispose() {
    for (final c in [_reference, _applicant, _coApplicant, _registration, _flat, _amount, _disbursement]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    final s = widget.sanction;
    final disbursement = Validate.cleanAmount(_disbursement.text);
    final values = {
      'sanctioned_on': isoDay(_date),
      'reference': _reference.text.trim(),
      'applicant': _applicant.text.trim(),
      'co_applicant': _coApplicant.text.trim(),
      'registration_name': _registration.text.trim(),
      'flat': _flat.text.trim(),
      'sanction_amount': Validate.cleanAmount(_amount.text),
      'disbursement_amount': disbursement.isEmpty ? null : disbursement,
    };
    submit<void>(
      (api) => s == null ? api.createSanction(values) : api.updateSanction(s.id, values),
      done: s == null ? 'Sanction added' : 'Changes saved',
    );
  }

  Widget _text(String label, TextEditingController controller, {String? Function(String?)? validator}) => LabeledField(
    label,
    child: TextFormField(
      controller: controller,
      maxLength: 100,
      textCapitalization: TextCapitalization.words,
      textInputAction: TextInputAction.next,
      decoration: const InputDecoration(counterText: ''),
      validator: validator,
    ),
  );

  Widget _money(String label, TextEditingController controller, String? Function(String?) validator) => LabeledField(
    label,
    child: TextFormField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: const InputDecoration(prefixText: '₹ '),
      validator: validator,
    ),
  );

  @override
  Widget build(BuildContext context) => Form(
    key: formKey,
    child: Column(
      children: [
        LabeledField('Date', child: DayField(value: _date, onChanged: (v) => setState(() => _date = v))),
        _text('Reference / HLC (optional)', _reference),
        _text('Applicant', _applicant, validator: (v) => Validate.required(v, 'Enter the applicant name')),
        _text('Co-applicant (optional)', _coApplicant),
        _text('Flat registration name (optional)', _registration),
        _text('Flat (optional)', _flat),
        _money('Sanction amount', _amount, Validate.amount),
        _money('Disbursement (optional)', _disbursement, Validate.optionalAmount),
        saveButton(widget.sanction == null ? 'Add sanction' : 'Save changes', _save),
      ],
    ),
  );
}
