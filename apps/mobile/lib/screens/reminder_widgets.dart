import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/format.dart';
import '../core/models.dart';
import '../core/notifications.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import '../core/validators.dart';
import '../widgets/common.dart';

class ReminderForm extends ConsumerStatefulWidget {
  const ReminderForm({super.key, required this.customerId, this.reminder, this.pending = 0});
  final String customerId;
  final Reminder? reminder;
  final double pending;
  @override
  ConsumerState<ReminderForm> createState() => _ReminderFormState();
}

String _plain(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

class _ReminderFormState extends ConsumerState<ReminderForm> with SheetForm {
  late final _description = TextEditingController(text: widget.reminder?.description);
  late final _amount = TextEditingController(
    text: switch (widget.reminder) {
      final r? => r.amount == null ? '' : _plain(r.amount!),
      null => widget.pending > 0 ? _plain(widget.pending) : '',
    },
  );
  late DateTime _due = widget.reminder?.dueAt ?? _tomorrowAtTen();

  static DateTime _tomorrowAtTen() {
    final now = toIst(DateTime.now());
    return fromIst(DateTime.utc(now.year, now.month, now.day + 1, 10));
  }

  @override
  void dispose() {
    _description.dispose();
    _amount.dispose();
    super.dispose();
  }

  void _save() {
    final amount = Validate.cleanAmount(_amount.text);
    final values = {
      'description': _description.text.trim(),
      'amount': amount.isEmpty ? null : amount,
      'due_at': _due.toUtc().toIso8601String(),
    };
    final existing = widget.reminder;
    submit<void>((api) async {
      if (existing != null) {
        await api.updateReminder(existing.id, values);
      } else {
        await api.createReminder({...values, 'customer_id': widget.customerId});
        await ReminderNotifications.instance.askPermission();
      }
    }, done: existing == null ? 'Reminder set' : 'Reminder updated');
  }

  @override
  Widget build(BuildContext context) => Form(
    key: formKey,
    child: Column(
      children: [
        LabeledField(
          'Description',
          child: TextFormField(
            controller: _description,
            autofocus: widget.reminder == null,
            maxLength: 300,
            minLines: 1,
            maxLines: 3,
            decoration: const InputDecoration(counterText: ''),
            validator: (v) => Validate.required(v, 'Describe the reminder'),
          ),
        ),
        LabeledField('Due', child: DateTimeField(value: _due, allowFuture: true, onChanged: (v) => setState(() => _due = v))),
        LabeledField(
          'Amount (optional)',
          child: TextFormField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(prefixText: '₹ '),
            validator: Validate.optionalAmount,
          ),
        ),
        saveButton(widget.reminder == null ? 'Set reminder' : 'Save changes', _save),
      ],
    ),
  );
}

class ReminderList extends ConsumerWidget {
  const ReminderList(this.items, {super.key, this.showCustomer = false});
  final List<Reminder> items;
  final bool showCustomer;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    children: [
      for (final (i, r) in items.indexed) ...[if (i > 0) const Divider(), _row(context, ref, r)],
    ],
  );

  Future<void> _whatsapp(BuildContext context, WidgetRef ref, Reminder r) async {
    final business = ref.read(profileProvider).value?.businessName ?? '';
    final amount = r.amount == null ? '' : ' of ${formatMoney(r.amount!)}';
    final text =
        'Hello ${r.customerName}, this is a reminder from $business about your payment$amount, '
        'due ${formatDate(r.dueAt)}.\n${r.description}\nThank you.';
    final messenger = ScaffoldMessenger.of(context);
    var opened = false;
    try {
      opened = await launchUrl(whatsappUri(r.customerMobile, text), mode: LaunchMode.externalApplication);
    } catch (_) {
      opened = false;
    }
    if (!opened) messenger.showSnackBar(const SnackBar(content: Text('WhatsApp could not be opened on this phone.')));
  }

  Widget _row(BuildContext context, WidgetRef ref, Reminder r) {
    ref.watch(profileProvider); // keeps the business name ready for the message
    final tag = switch (r.status) {
      ReminderStatus.pending => const Tag('Pending', AppColors.warn, AppColors.warnSoft),
      ReminderStatus.overdue => const Tag('Overdue', AppColors.debit, AppColors.debitSoft),
      ReminderStatus.completed => const Tag('Completed', AppColors.credit, AppColors.creditSoft),
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 4, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showCustomer)
            InkWell(
              onTap: () => context.push('/customers/${r.customerId}?tab=reminders'),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(r.customerName, style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
            ),
          Text(
            r.description,
            style: TextStyle(
              fontWeight: showCustomer ? null : FontWeight.w500,
              color: r.isDone ? AppColors.muted : null,
              decoration: r.isDone ? TextDecoration.lineThrough : null,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              tag,
              Text(
                '${formatDateTime(r.dueAt)}${r.amount == null ? '' : ' · ${formatMoney(r.amount!)}'}',
                style: const TextStyle(color: AppColors.muted, fontSize: 13),
              ),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              IconButton(
                tooltip: r.isDone ? 'Reopen reminder' : 'Mark completed',
                icon: Icon(r.isDone ? Icons.undo : Icons.check),
                onPressed: () => runWrite(
                  context,
                  ref,
                  (api) => api.updateReminder(r.id, {'completed_at': r.isDone ? null : DateTime.now().toUtc().toIso8601String()}),
                  done: r.isDone ? 'Reminder reopened' : 'Reminder completed',
                ),
              ),
              if (!r.isDone)
                IconButton(
                  tooltip: 'Send on WhatsApp',
                  color: AppColors.credit,
                  icon: const Icon(Icons.chat_outlined),
                  onPressed: () => _whatsapp(context, ref, r),
                ),
              IconButton(
                tooltip: 'Edit reminder',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => showForm<void>(context, title: 'Edit reminder', child: ReminderForm(customerId: r.customerId, reminder: r)),
              ),
              IconButton(
                tooltip: 'Delete reminder',
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  if (await confirmDelete(context, title: 'Delete this reminder?', body: r.description) && context.mounted) {
                    await runWrite(context, ref, (api) => api.deleteReminder(r.id), done: 'Reminder deleted');
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}
