import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/models.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'customer_form.dart';

const _blank = (search: '', status: 'all', balance: 'all', sort: 'recent');

class CustomersScreen extends ConsumerStatefulWidget {
  const CustomersScreen({super.key});
  @override
  ConsumerState<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends ConsumerState<CustomersScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  CustomerQuery _q = _blank;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _set({String? search, String? status, String? balance, String? sort}) => setState(
    () => _q = (search: search ?? _q.search, status: status ?? _q.status, balance: balance ?? _q.balance, sort: sort ?? _q.sort),
  );

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(customersProvider(_q));
    final filtered = _q.search.isNotEmpty || _q.status != 'all' || _q.balance != 'all';
    Widget chip(String label, bool selected, VoidCallback onTap) => Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(label: Text(label), selected: selected, onSelected: (_) => onTap()),
    );
    return Scaffold(
      appBar: AppBar(
        title: const Text('Customers'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Sort',
            icon: const Icon(Icons.sort),
            initialValue: _q.sort,
            onSelected: (v) => _set(sort: v),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'recent', child: Text('Newest first')),
              PopupMenuItem(value: 'name', child: Text('Name')),
              PopupMenuItem(value: 'balance', child: Text('Highest due')),
            ],
          ),
        ],
      ),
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
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                chip('Owes you', _q.balance == 'due', () => _set(balance: _q.balance == 'due' ? 'all' : 'due')),
                chip('Advance', _q.balance == 'advance', () => _set(balance: _q.balance == 'advance' ? 'all' : 'advance')),
                chip('Settled', _q.balance == 'settled', () => _set(balance: _q.balance == 'settled' ? 'all' : 'settled')),
                chip('Active', _q.status == 'active', () => _set(status: _q.status == 'active' ? 'all' : 'active')),
                chip('Inactive', _q.status == 'inactive', () => _set(status: _q.status == 'inactive' ? 'all' : 'inactive')),
              ],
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
                              builder: (_) => filtered
                                  ? EmptyState(
                                      icon: Icons.search_off,
                                      title: 'No customers match',
                                      body: 'Try another name or number, or clear the filters.',
                                      action: OutlinedButton(
                                        onPressed: () {
                                          _search.clear();
                                          setState(() => _q = _blank);
                                        },
                                        child: const Text('Clear filters'),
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
      return Panel(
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
    },
  );
}
