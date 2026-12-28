import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/format.dart';
import '../core/models.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'customer_form.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: Text(ref.watch(profileProvider).value?.businessName ?? 'Dashboard')),
    floatingActionButton: FloatingActionButton.extended(
      heroTag: 'dashboard-add',
      onPressed: () => addCustomer(context),
      icon: const Icon(Icons.person_add_alt),
      label: const Text('Add customer'),
    ),
    body: RefreshIndicator(
      onRefresh: () async {
        ref.read(revisionProvider.notifier).bump();
        await ref.read(dashboardProvider.future);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
        children: [
          AsyncView(ref.watch(dashboardProvider), builder: (d) => _Totals(d)),
          const SizedBox(height: 24),
          const _Heading('Who owes you most'),
          Panel(
            child: AsyncView(
              ref.watch(topDueProvider),
              skeletonRows: 2,
              builder: (rows) => rows.isEmpty
                  ? const EmptyState(icon: Icons.verified_outlined, title: 'Nothing outstanding', body: 'Customers with a balance to pay appear here.')
                  : Column(
                      children: [
                        for (final c in rows)
                          ListTile(
                            title: Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                            subtitle: Text(c.mobile),
                            trailing: Money(c.balance, color: AppColors.debit),
                            onTap: () => context.push('/customers/${c.id}?tab=ledger'),
                          ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 24),
          const _Heading('Next reminders'),
          Panel(
            child: AsyncView(
              ref.watch(remindersProvider(null)),
              skeletonRows: 2,
              builder: (all) {
                final open = all.where((r) => !r.isDone).take(5);
                return open.isEmpty
                    ? const EmptyState(icon: Icons.event_available_outlined, title: 'No reminders due', body: 'Open a customer to set one.')
                    : Column(
                        children: [
                          for (final r in open)
                            ListTile(
                              title: Text(r.customerName, maxLines: 1, overflow: TextOverflow.ellipsis),
                              subtitle: Text(formatDateTime(r.dueAt)),
                              trailing: r.status == ReminderStatus.overdue
                                  ? const Tag('Overdue', AppColors.debit, AppColors.debitSoft)
                                  : r.amount == null
                                  ? null
                                  : Money(r.amount!),
                              onTap: () => context.push('/customers/${r.customerId}?tab=reminders'),
                            ),
                        ],
                      );
              },
            ),
          ),
        ],
      ),
    ),
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Semantics(header: true, child: Text(text, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600))),
  );
}

class _Totals extends StatelessWidget {
  const _Totals(this.d);
  final Dashboard d;
  @override
  Widget build(BuildContext context) {
    const soft = TextStyle(color: Color(0xCCFFFFFF));
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: AppColors.brand, borderRadius: BorderRadius.circular(18)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Total outstanding', style: soft),
              const SizedBox(height: 4),
              FittedBox(fit: BoxFit.scaleDown, child: Money(d.outstanding, size: 38, color: Colors.white)),
              const SizedBox(height: 16),
              Text(
                d.pendingCustomers == 0
                    ? 'No pending payments'
                    : 'Pending from ${d.pendingCustomers} ${d.pendingCustomers == 1 ? 'customer' : 'customers'}',
                style: soft,
              ),
              if (d.advance > 0) Text('${formatMoney(d.advance)} held as advance', style: soft),
            ],
          ),
        ),
        const SizedBox(height: 12),
        StatGrid([
          StatTile(label: 'Total debit', amount: d.debit, color: AppColors.debit, hint: 'You gave'),
          StatTile(label: 'Total credit', amount: d.credit, color: AppColors.credit, hint: 'You got'),
          StatTile(label: 'Payments received', amount: d.received),
          StatTile(label: 'Pending payments', text: '${d.pendingCustomers}', hint: 'Customers who owe you'),
          StatTile(label: 'Customers', text: '${d.customers}', hint: '${d.active} active'),
          StatTile(label: 'Upcoming reminders', text: '${d.upcoming}', hint: d.overdue > 0 ? '${d.overdue} overdue' : 'None overdue'),
        ]),
      ],
    );
  }
}
