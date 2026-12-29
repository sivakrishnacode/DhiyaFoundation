import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/api.dart';
import '../core/files.dart';
import '../core/format.dart';
import '../core/models.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'customer_form.dart';

const _blank = (search: '', month: '');

class CustomersScreen extends ConsumerStatefulWidget {
  const CustomersScreen({super.key});
  @override
  ConsumerState<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends ConsumerState<CustomersScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  CustomerQuery _q = _blank;
  String? _downloading;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _set({String? search, String? month}) => setState(() => _q = (search: search ?? _q.search, month: month ?? _q.month));

  Future<void> _downloadBill(String month) async {
    if (_downloading != null) return;
    setState(() => _downloading = month);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final bytes = await ref.read(apiProvider).billDocx(month);
      const type = 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
      if (await saveToDevice('Bill-$month.docx', type, bytes)) {
        messenger.showSnackBar(const SnackBar(content: Text('Word file saved to your phone')));
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyError(e)), backgroundColor: AppColors.debit));
    }
    if (mounted) setState(() => _downloading = null);
  }

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(customersProvider(_q));
    final now = DateTime.now();
    final months = monthsSince(ref.watch(firstCustomerProvider).value ?? now, now);
    return Scaffold(
      appBar: AppBar(title: const Text('Customers')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'customers-add',
        onPressed: () => addCustomer(context),
        icon: const Icon(Icons.person_add_alt),
        label: const Text('Add customer'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(hintText: 'Search name or mobile', prefixIcon: Icon(Icons.search)),
              onChanged: (v) {
                _debounce?.cancel();
                _debounce = Timer(const Duration(milliseconds: 250), () => _set(search: v));
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: DropdownButtonFormField<String>(
              // A new key shows the month again after the filter is cleared.
              key: ValueKey(_q.month),
              initialValue: months.contains(_q.month) ? _q.month : '',
              isExpanded: true,
              decoration: const InputDecoration(prefixIcon: Icon(Icons.calendar_month_outlined)),
              items: [
                const DropdownMenuItem(value: '', child: Text('All months')),
                for (final m in months) DropdownMenuItem(value: m, child: Text(monthName(m))),
              ],
              onChanged: (m) => _set(month: m ?? ''),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                ref.read(revisionProvider.notifier).bump();
                await ref.read(customersProvider(_q).future);
              },
              child: NotificationListener<ScrollNotification>(
                onNotification: (n) {
                  if (n.metrics.axis == Axis.vertical && n.metrics.extentAfter < 400) {
                    ref.read(customersProvider(_q).notifier).loadMore();
                  }
                  return false;
                },
                child: list.hasValue && list.requireValue.rows.isNotEmpty
                    ? _rows(list.requireValue)
                    : ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(16),
                        children: [
                          Panel(
                            child: AsyncView(
                              list,
                              skeletonRows: 7,
                              builder: (_) => _q != _blank
                                  ? EmptyState(
                                      icon: Icons.search_off,
                                      title: 'No customers match',
                                      body: 'Try another name, number or month.',
                                      action: OutlinedButton(
                                        onPressed: () {
                                          _search.clear();
                                          setState(() => _q = _blank);
                                        },
                                        child: const Text('Show all customers'),
                                      ),
                                    )
                                  : const EmptyState(
                                      icon: Icons.person_add_alt,
                                      title: 'Add your first customer',
                                      body: 'Then record what you gave and what you got.',
                                    ),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _rows(PagedState<Customer> page) => ListView.separated(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
    itemCount: page.rows.length + (page.hasMore ? 1 : 0),
    separatorBuilder: (_, _) => const SizedBox(height: 8),
    itemBuilder: (context, i) {
      if (i == page.rows.length) {
        return const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()));
      }
      final c = page.rows[i];
      final month = monthOf(c.createdAt);
      final row = Panel(
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          leading: CircleAvatar(
            backgroundColor: AppColors.brandSoft,
            child: Text(c.name.characters.first.toUpperCase(), style: const TextStyle(color: AppColors.brand, fontWeight: FontWeight.w600)),
          ),
          title: Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(c.isActive ? c.mobile : '${c.mobile} · Inactive', style: const TextStyle(color: AppColors.muted)),
          trailing: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Money(c.balance.abs(), color: AppColors.balance(c.balance)),
              Text(balanceLabel(c.balance), style: const TextStyle(color: AppColors.muted, fontSize: 12)),
            ],
          ),
          onTap: () => context.push('/customers/${c.id}?tab=ledger'),
        ),
      );
      if (i > 0 && monthOf(page.rows[i - 1].createdAt) == month) return row;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(monthName(month), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                ),
              ),
              TextButton.icon(
                onPressed: _downloading == null ? () => _downloadBill(month) : null,
                icon: _downloading == month
                    ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.file_download_outlined, size: 20),
                label: const Text('Word bill'),
              ),
            ],
          ),
          row,
        ],
      );
    },
  );
}
