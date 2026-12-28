import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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

  @override
  Widget build(BuildContext context, WidgetRef ref) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (label, value) in [
              ('Customer name', c.name),
              ('Mobile number', c.mobile),
              ('Email', c.email ?? 'Not added'),
              ('Address', c.address.isEmpty ? 'Not added' : c.address),
              ('Customer ID', c.code),
              ('Created', formatDateTime(c.createdAt)),
            ]) ...[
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
              onPressed: () => showForm<String>(context, title: 'Edit customer', child: CustomerForm(customer: c)),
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
