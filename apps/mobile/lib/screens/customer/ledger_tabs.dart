import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';
import 'entry_widgets.dart';

/// A scrolling list of entries under a header, shared by three sections.
class _EntryScroll extends ConsumerWidget {
  const _EntryScroll({required this.query, required this.header, required this.empty, required this.row});
  final EntryQuery query;
  final List<Widget> header;
  final Widget empty;
  final Widget Function(LedgerEntry e) row;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(entriesProvider(query));
    final page = list.value;
    final rows = page?.rows ?? const <LedgerEntry>[];
    return RefreshIndicator(
      onRefresh: () async {
        ref.read(revisionProvider.notifier).bump();
        await ref.read(entriesProvider(query).future);
      },
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.axis == Axis.vertical && n.metrics.extentAfter < 400) ref.read(entriesProvider(query).notifier).loadMore();
          return false;
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 12), sliver: SliverList.list(children: header)),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              sliver: rows.isEmpty
                  ? SliverToBoxAdapter(child: Panel(child: AsyncView(list, builder: (_) => empty)))
                  : SliverList.separated(
                      itemCount: rows.length + (page!.hasMore ? 1 : 0),
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, i) => i == rows.length
                          ? const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator()))
                          : Panel(child: InkWell(onTap: () => openEntry(context, rows[i]), child: row(rows[i]))),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EntryRow extends StatelessWidget {
  const _EntryRow({required this.title, required this.subtitle, required this.entry, this.note});
  final String title, subtitle;
  final LedgerEntry entry;
  final String? note;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 15)),
              const SizedBox(height: 2),
              Text(subtitle, style: const TextStyle(color: AppColors.muted, fontSize: 13, fontFeatures: tabularFigures)),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Money(entry.amount, color: entry.isCredit ? AppColors.credit : AppColors.debit),
            if (note != null) Text(note!, style: const TextStyle(color: AppColors.muted, fontSize: 13, fontFeatures: tabularFigures)),
          ],
        ),
      ],
    ),
  );
}

class LedgerTab extends StatefulWidget {
  const LedgerTab(this.customer, {super.key});
  final Customer customer;
  @override
  State<LedgerTab> createState() => _LedgerTabState();
}

class _LedgerTabState extends State<LedgerTab> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  @override
  Widget build(BuildContext context) {
    super.build(context);
    final c = widget.customer;
    return _EntryScroll(
      query: (customerId: c.id, type: 'all', paymentsOnly: false, from: null, to: null),
      header: [
        StatGrid([
          StatTile(label: 'Total debit', amount: c.totalDebit, color: AppColors.debit),
          StatTile(label: 'Total credit', amount: c.totalCredit, color: AppColors.credit),
        ]),
        const SizedBox(height: 12),
        StatTile(
          label: c.balance == 0 ? 'Current balance' : 'Current balance: ${balanceLabel(c.balance).toLowerCase()}',
          amount: c.balance.abs(),
          color: AppColors.balance(c.balance),
        ),
      ],
      empty: const EmptyState(
        icon: Icons.menu_book_outlined,
        title: 'No entries yet',
        body: 'Use “You gave” for goods or money given on credit, and “You got” when it comes back.',
      ),
      row: (e) => _EntryRow(title: e.title, subtitle: formatDateTime(e.occurredAt), entry: e, note: 'Bal. ${formatMoney(e.runningBalance)}'),
    );
  }
}

class TransactionsTab extends StatefulWidget {
  const TransactionsTab(this.customer, {super.key});
  final Customer customer;
  @override
  State<TransactionsTab> createState() => _TransactionsTabState();
}

class _TransactionsTabState extends State<TransactionsTab> with AutomaticKeepAliveClientMixin {
  String _type = 'all';
  DateTime? _from, _to;
  @override
  bool get wantKeepAlive => true;
  @override
  Widget build(BuildContext context) {
    super.build(context);
    final filtered = _type != 'all' || _from != null;
    return _EntryScroll(
      query: (customerId: widget.customer.id, type: _type, paymentsOnly: false, from: _from, to: _to),
      header: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final (value, label) in const [('all', 'All'), ('credit', 'Credit'), ('debit', 'Debit')])
              ChoiceChip(label: Text(label), selected: _type == value, onSelected: (_) => setState(() => _type = value)),
            DateRangeChips(
              from: _from,
              to: _to,
              onChanged: (from, to) => setState(() {
                _from = from;
                _to = to;
              }),
            ),
          ],
        ),
      ],
      empty: EmptyState(
        icon: Icons.receipt_long_outlined,
        title: filtered ? 'Nothing in this range' : 'No transactions yet',
        body: filtered ? 'Choose other dates or clear the filters.' : 'Entries and payments for this customer appear here.',
      ),
      row: (e) => _EntryRow(
        title: formatDateTime(e.occurredAt),
        subtitle: [if (e.mode != null) e.mode!.label, if (e.notes.isNotEmpty) e.notes].join(' · '),
        entry: e,
        note: e.isCredit ? 'Credit' : 'Debit',
      ),
    );
  }
}

class PaymentsTab extends StatefulWidget {
  const PaymentsTab(this.customer, {super.key});
  final Customer customer;
  @override
  State<PaymentsTab> createState() => _PaymentsTabState();
}

class _PaymentsTabState extends State<PaymentsTab> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  @override
  Widget build(BuildContext context) {
    super.build(context);
    final c = widget.customer;
    return _EntryScroll(
      query: (customerId: c.id, type: 'all', paymentsOnly: true, from: null, to: null),
      header: [
        StatGrid([
          StatTile(label: 'Total received', amount: c.totalReceived, color: AppColors.credit),
          StatTile(label: 'Pending amount', amount: c.pending, color: c.pending > 0 ? AppColors.debit : null),
        ]),
        const SizedBox(height: 20),
        const Text('Payment history', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
      ],
      empty: const EmptyState(
        icon: Icons.payments_outlined,
        title: 'No payments yet',
        body: 'Payments you record here also reduce the ledger balance.',
      ),
      row: (e) => _EntryRow(
        title: e.mode?.label ?? 'Payment',
        subtitle: [formatDateTime(e.occurredAt), if (e.reference != null) 'Ref ${e.reference}', if (e.notes.isNotEmpty) e.notes].join('\n'),
        entry: e,
      ),
    );
  }
}
