import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/format.dart';
import '../core/models.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import '../core/validators.dart';
import '../widgets/common.dart';
import 'share_table.dart';

/// Loans still being worked on. They are not linked to customers or the ledger.
class FollowUpsScreen extends ConsumerWidget {
  const FollowUpsScreen({super.key});

  void _form(BuildContext context, [FollowUpLoan? loan]) => showForm<void>(
    context,
    title: loan == null ? 'Add follow-up loan' : 'Edit follow-up loan',
    child: FollowUpForm(loan: loan),
  );

  Future<void> _delete(BuildContext context, WidgetRef ref, FollowUpLoan l) async {
    final ok = await confirmDelete(
      context,
      title: 'Delete this follow-up loan?',
      body: '${l.customerName}, ${formatMoney(l.amount)} will be deleted. You cannot undo this.',
    );
    if (!ok || !context.mounted) return;
    await runWrite(context, ref, (api) => api.deleteFollowUp(l.id), done: 'Follow-up loan deleted');
  }

  static TableImage _table(List<FollowUpLoan> loans) => TableImage(
    title: 'Follow-up loans',
    columns: const ['No.', 'Customer name', 'Project name', 'Bank', 'Date', 'Loan amount'],
    amounts: 1,
    rows: [
      for (final (i, l) in loans.indexed) ['${i + 1}', l.customerName, l.projectName, l.bank, formatDate(l.createdAt), formatMoney(l.amount)],
    ],
    total: ['', 'Total', '', '', '', formatMoney(sumAmounts(loans.map((l) => l.amount)))],
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(
      title: const Text('Follow-up loans'),
      actions: [
        if (ref.watch(followUpsProvider).value case final loans? when loans.isNotEmpty) ShareTableButton(_table(loans), file: 'follow-up-loans'),
      ],
    ),
    floatingActionButton: FloatingActionButton.extended(
      heroTag: 'follow-ups-add',
      onPressed: () => _form(context),
      icon: const Icon(Icons.add),
      label: const Text('Add loan'),
    ),
    body: RefreshIndicator(
      onRefresh: () async {
        ref.read(revisionProvider.notifier).bump();
        await ref.read(followUpsProvider.future);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
        children: [
          Panel(
            child: AsyncView(
              ref.watch(followUpsProvider),
              builder: (loans) => loans.isEmpty
                  ? const EmptyState(icon: Icons.handshake_outlined, title: 'No follow-up loans', body: 'Add the loans you are still working on.')
                  : Column(
                      children: [
                        for (final (i, l) in loans.indexed) ...[if (i > 0) const Divider(), _row(context, ref, l)],
                      ],
                    ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _row(BuildContext context, WidgetRef ref, FollowUpLoan l) => ListTile(
    contentPadding: const EdgeInsets.only(left: 16, right: 4),
    title: Text(l.customerName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
    subtitle: Text(
      [l.projectName, l.bank, formatDate(l.createdAt)].where((s) => s.isNotEmpty).join(' · '),
      style: const TextStyle(color: AppColors.muted),
    ),
    onTap: () => _form(context, l),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Money(l.amount),
        PopupMenuButton<VoidCallback>(
          tooltip: 'Options for ${l.customerName}',
          onSelected: (run) => run(),
          itemBuilder: (_) => [
            PopupMenuItem(value: () => _form(context, l), child: const Text('Edit')),
            PopupMenuItem(value: () => _delete(context, ref, l), child: const Text('Delete')),
          ],
        ),
      ],
    ),
  );
}

class FollowUpForm extends ConsumerStatefulWidget {
  const FollowUpForm({super.key, this.loan});
  final FollowUpLoan? loan;
  @override
  ConsumerState<FollowUpForm> createState() => _FollowUpFormState();
}

class _FollowUpFormState extends ConsumerState<FollowUpForm> with SheetForm {
  late final _name = TextEditingController(text: widget.loan?.customerName);
  late final _project = TextEditingController(text: widget.loan?.projectName);
  late final _amount = TextEditingController(
    text: switch (widget.loan?.amount) {
      null => '',
      final a => a == a.roundToDouble() ? a.toStringAsFixed(0) : a.toStringAsFixed(2),
    },
  );
  late final _bank = TextEditingController(text: widget.loan?.bank);

  @override
  void dispose() {
    for (final c in [_name, _project, _amount, _bank]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    final loan = widget.loan;
    final values = {
      'customer_name': _name.text.trim(),
      'project_name': _project.text.trim(),
      'loan_amount': Validate.cleanAmount(_amount.text),
      'bank': _bank.text.trim(),
    };
    submit<void>(
      (api) => loan == null ? api.createFollowUp(values) : api.updateFollowUp(loan.id, values),
      done: loan == null ? 'Follow-up loan added' : 'Changes saved',
    );
  }

  Widget _text(String label, TextEditingController controller, int max, {String? Function(String?)? validator, bool autofocus = false}) =>
      LabeledField(
        label,
        child: TextFormField(
          controller: controller,
          autofocus: autofocus,
          maxLength: max,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(counterText: ''),
          validator: validator,
        ),
      );

  @override
  Widget build(BuildContext context) => Form(
    key: formKey,
    child: Column(
      children: [
        _text('Customer name', _name, 100, validator: Validate.name, autofocus: widget.loan == null),
        _text('Project name (optional)', _project, 150),
        LabeledField(
          'Loan amount',
          child: TextFormField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(prefixText: '₹ '),
            validator: Validate.amount,
          ),
        ),
        _text('Bank (optional)', _bank, 100),
        saveButton(widget.loan == null ? 'Add loan' : 'Save changes', _save),
      ],
    ),
  );
}
