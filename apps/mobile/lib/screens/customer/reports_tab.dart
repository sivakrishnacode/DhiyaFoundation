import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/api.dart';
import '../../core/files.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';

typedef MonthTotal = ({String month, double debit, double credit});

/// Sums in paise so long statements do not collect floating point error.
List<MonthTotal> monthlyTotals(List<LedgerEntry> entries) {
  final months = <String, ({int debit, int credit})>{};
  for (final e in entries) {
    final month = formatDate(e.occurredAt).substring(3);
    final m = months[month] ?? (debit: 0, credit: 0);
    final paise = (e.amount * 100).round();
    months[month] = e.isCredit ? (debit: m.debit, credit: m.credit + paise) : (debit: m.debit + paise, credit: m.credit);
  }
  return [for (final m in months.entries) (month: m.key, debit: m.value.debit / 100, credit: m.value.credit / 100)];
}

class ReportsTab extends ConsumerStatefulWidget {
  const ReportsTab(this.customer, {super.key});
  final Customer customer;
  @override
  ConsumerState<ReportsTab> createState() => _ReportsTabState();
}

class _ReportsTabState extends ConsumerState<ReportsTab> with AutomaticKeepAliveClientMixin {
  var _kind = ReportKind.ledger;
  DateTime? _from, _to;
  bool _busy = false;
  @override
  bool get wantKeepAlive => true;

  /// Downloads to a place the user picks, or opens the system sheet for WhatsApp, email and printing.
  Future<void> _export(BuildContext button, {required bool download}) async {
    if (_busy) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    // iPads need to know where the share sheet points.
    final box = button.findRenderObject() as RenderBox?;
    final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
    try {
      final c = widget.customer;
      final name = '${c.code}-${_kind.name}.pdf';
      final bytes = await ref.read(apiProvider).statementPdf(c.id, _kind, _from, _to);
      if (download) {
        if (await saveToDevice(name, 'application/pdf', bytes)) {
          messenger.showSnackBar(const SnackBar(content: Text('PDF saved to your phone')));
        }
        if (mounted) setState(() => _busy = false);
        return;
      }
      final XFile file;
      if (kIsWeb) {
        file = XFile.fromData(bytes, mimeType: 'application/pdf', name: name);
      } else {
        final path = '${(await getTemporaryDirectory()).path}/$name';
        await File(path).writeAsBytes(bytes, flush: true);
        file = XFile(path, mimeType: 'application/pdf');
      }
      await SharePlus.instance.share(ShareParams(files: [file], subject: '${_kind.title}: ${c.name}', sharePositionOrigin: origin));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyError(e)), backgroundColor: AppColors.debit));
    }
    if (mounted) setState(() => _busy = false);
  }

  void _range(DateTime? from, DateTime? to) => setState(() {
    _from = from;
    _to = to;
  });

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final now = toIst(DateTime.now());
    final today = DateTime(now.year, now.month, now.day);
    final monthStart = DateTime(now.year, now.month);
    final yearStart = DateTime(now.month >= 4 ? now.year : now.year - 1, 4);
    final statement = ref.watch(statementProvider((id: widget.customer.id, from: _from, to: _to)));
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        LabeledField(
          'Report',
          child: DropdownButtonFormField<ReportKind>(
            initialValue: _kind,
            isExpanded: true,
            items: [for (final k in ReportKind.values) DropdownMenuItem(value: k, child: Text(k.title))],
            onChanged: (k) => setState(() => _kind = k ?? _kind),
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            ChoiceChip(label: const Text('This month'), selected: _from == monthStart && _to == today, onSelected: (on) => on ? _range(monthStart, today) : _range(null, null)),
            ChoiceChip(label: const Text('Financial year'), selected: _from == yearStart && _to == today, onSelected: (on) => on ? _range(yearStart, today) : _range(null, null)),
            DateRangeChips(from: _from, to: _to, onChanged: _range),
          ],
        ),
        const SizedBox(height: 12),
        Builder(builder: (button) => SubmitButton(label: 'Download PDF', busy: _busy, onPressed: () => _export(button, download: true))),
        const SizedBox(height: 8),
        Builder(
          builder: (button) => OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            icon: const Icon(Icons.share_outlined, size: 18),
            label: const Text('Share PDF'),
            onPressed: _busy ? null : () => _export(button, download: false),
          ),
        ),
        const SizedBox(height: 16),
        AsyncView(statement, builder: (s) => _Preview(_kind, s)),
      ],
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview(this.kind, this.s);
  final ReportKind kind;
  final Statement s;

  @override
  Widget build(BuildContext context) {
    final pending = s.closing > 0 ? s.closing : 0;
    final stats = kind == ReportKind.payments
        ? [
            StatTile(label: 'Total received', amount: s.received, color: AppColors.credit),
            StatTile(label: 'Pending amount', amount: pending),
          ]
        : [
            StatTile(label: 'Opening balance', amount: s.opening),
            StatTile(label: 'Closing balance', amount: s.closing),
            StatTile(label: 'Total debit', amount: s.debit, color: AppColors.debit),
            StatTile(label: 'Total credit', amount: s.credit, color: AppColors.credit),
          ];
    if (kind == ReportKind.outstanding) {
      return Column(
        children: [
          StatGrid(stats),
          const SizedBox(height: 12),
          Panel(
            padding: const EdgeInsets.all(28),
            child: Center(
              child: Column(
                children: [
                  Text(balanceLabel(s.closing), style: const TextStyle(color: AppColors.muted)),
                  Money(s.closing.abs(), size: 34, color: AppColors.balance(s.closing)),
                ],
              ),
            ),
          ),
        ],
      );
    }
    final rows = kind == ReportKind.summary
        ? [
            for (final m in monthlyTotals(s.entries))
              (m.month, 'Debit ${formatMoney(m.debit)}\nCredit ${formatMoney(m.credit)}', formatMoney(m.debit - m.credit), AppColors.ink, 'Net'),
          ]
        : [
            for (final e in s.entries)
              if (kind != ReportKind.payments || e.isPayment)
                (
                  kind == ReportKind.payments ? e.mode?.label ?? 'Payment' : e.title,
                  [formatDateTime(e.occurredAt), if (kind != ReportKind.ledger && e.reference != null) 'Ref ${e.reference}'].join('\n'),
                  formatMoney(e.amount),
                  e.isCredit ? AppColors.credit : AppColors.debit,
                  switch (kind) {
                    ReportKind.ledger => 'Bal. ${formatMoney(e.runningBalance)}',
                    ReportKind.transactions => e.isCredit ? 'Credit' : 'Debit',
                    _ => '',
                  },
                ),
          ];
    return Column(
      children: [
        StatGrid(stats),
        const SizedBox(height: 12),
        Panel(
          child: rows.isEmpty
              ? const EmptyState(icon: Icons.description_outlined, title: 'Nothing recorded', body: 'There are no entries in this period.')
              : Column(
                  children: [
                    for (final (i, (title, subtitle, amount, color, note)) in rows.take(50).indexed) ...[
                      if (i > 0) const Divider(),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w500)),
                                  Text(subtitle, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(amount, style: TextStyle(color: color, fontWeight: FontWeight.w600, fontFeatures: tabularFigures)),
                                if (note.isNotEmpty) Text(note, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (rows.length > 50)
                      Padding(
                        padding: const EdgeInsets.all(14),
                        child: Text('${rows.length - 50} more in the PDF', style: const TextStyle(color: AppColors.muted)),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}
