import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';
import '../reminder_widgets.dart';
import 'details_tab.dart';
import 'entry_widgets.dart';
import 'ledger_tabs.dart';
import 'reports_tab.dart';

const _tabs = ['details', 'ledger', 'transactions', 'payments', 'reminders', 'reports'];

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key, required this.id, this.initialTab});
  final String id;
  final String? initialTab;
  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> with SingleTickerProviderStateMixin {
  late final _tab = TabController(
    length: _tabs.length,
    vsync: this,
    initialIndex: _tabs.contains(widget.initialTab) ? _tabs.indexOf(widget.initialTab!) : 0,
  )..addListener(() => setState(() {}));

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(customerProvider(widget.id));
    final c = value.value;
    if (c == null) {
      return Scaffold(
        appBar: AppBar(),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            AsyncView(
              value,
              skeletonRows: 6,
              builder: (_) => const Panel(
                child: EmptyState(icon: Icons.person_off_outlined, title: 'Customer not found', body: 'This customer may have been deleted.'),
              ),
            ),
          ],
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 64,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 19)),
            Text(
              c.isActive ? c.code : '${c.code} · Inactive',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w400, color: AppColors.muted),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Money(c.balance.abs(), size: 19, color: AppColors.balance(c.balance)),
                Text(balanceLabel(c.balance), style: const TextStyle(fontSize: 12, color: AppColors.muted)),
              ],
            ),
          ),
        ],
        bottom: TabBar(
          controller: _tab,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: const [
            Tab(text: 'Personal details'),
            Tab(text: 'Ledger'),
            Tab(text: 'Transactions'),
            Tab(text: 'Payments'),
            Tab(text: 'Reminders'),
            Tab(text: 'Reports'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tab,
        children: [
          DetailsTab(c),
          LedgerTab(c),
          TransactionsTab(c),
          PaymentsTab(c),
          _RemindersTab(c),
          ReportsTab(c),
        ],
      ),
      bottomNavigationBar: _actions(c),
    );
  }

  /// The main action of each section stays within thumb reach.
  Widget? _actions(Customer c) {
    void entry(EntryKind kind, String title) =>
        showForm<void>(context, title: title, child: EntryForm(customerId: c.id, kind: kind, pending: c.pending));
    final buttons = switch (_tabs[_tab.index]) {
      'ledger' || 'transactions' => [
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: AppColors.debit),
          icon: const Icon(Icons.north_east, size: 18),
          label: const Text('You gave'),
          onPressed: () => entry(EntryKind.debit, 'You gave'),
        ),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: AppColors.credit),
          icon: const Icon(Icons.south_west, size: 18),
          label: const Text('You got'),
          onPressed: () => entry(EntryKind.credit, 'You got'),
        ),
      ],
      'payments' => [
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: AppColors.credit),
          icon: const Icon(Icons.payments_outlined, size: 20),
          label: const Text('Record payment'),
          onPressed: () => entry(EntryKind.payment, 'Record payment'),
        ),
      ],
      'reminders' => [
        FilledButton.icon(
          icon: const Icon(Icons.add_alarm, size: 20),
          label: const Text('New reminder'),
          onPressed: () => showForm<void>(context, title: 'New reminder', child: ReminderForm(customerId: c.id, pending: c.pending)),
        ),
      ],
      _ => const <Widget>[],
    };
    if (buttons.isEmpty) return null;
    return Material(
      color: Colors.white,
      elevation: 8,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              for (final (i, b) in buttons.indexed) ...[if (i > 0) const SizedBox(width: 12), Expanded(child: b)],
            ],
          ),
        ),
      ),
    );
  }
}

class _RemindersTab extends ConsumerStatefulWidget {
  const _RemindersTab(this.customer);
  final Customer customer;
  @override
  ConsumerState<_RemindersTab> createState() => _RemindersTabState();
}

class _RemindersTabState extends ConsumerState<_RemindersTab> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Panel(
          child: AsyncView(
            ref.watch(remindersProvider(widget.customer.id)),
            builder: (rows) => rows.isEmpty
                ? const EmptyState(icon: Icons.alarm, title: 'No reminders', body: 'Set a due date and send the reminder on WhatsApp when it is time.')
                : ReminderList(rows),
          ),
        ),
      ],
    );
  }
}
