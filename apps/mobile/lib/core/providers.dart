import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'api.dart';
import 'models.dart';

final apiProvider = Provider<Api>((ref) => Api(Supabase.instance.client));

/// Every read watches this number. Raising it refreshes all screens, because one
/// entry changes the ledger, the customer list and the dashboard together.
final revisionProvider = NotifierProvider<Revision, int>(Revision.new);

class Revision extends Notifier<int> {
  @override
  int build() => 0;
  void bump() => state++;
}

/// Refreshes when another device changes something.
final liveSyncProvider = Provider.autoDispose<void>((ref) {
  final db = ref.watch(apiProvider).db;
  Timer? timer;
  void refresh(Object? _) {
    timer?.cancel();
    timer = Timer(const Duration(milliseconds: 250), () => ref.read(revisionProvider.notifier).bump());
  }

  final channel = db.channel('ledger');
  for (final table in ['customers', 'transactions', 'reminders', 'follow_up_loans', 'sanctions']) {
    channel.onPostgresChanges(event: PostgresChangeEvent.all, schema: 'public', table: table, callback: refresh);
  }
  channel.subscribe();
  ref.onDispose(() {
    timer?.cancel();
    unawaited(db.removeChannel(channel));
  });
});

Api _read(Ref ref) {
  ref.watch(revisionProvider);
  return ref.watch(apiProvider);
}

final profileProvider = FutureProvider.autoDispose<Profile>((ref) => _read(ref).profile());
final dashboardProvider = FutureProvider.autoDispose<Dashboard>((ref) => _read(ref).dashboard());
final followUpsProvider = FutureProvider.autoDispose<List<FollowUpLoan>>((ref) => _read(ref).followUps());
final sanctionsProvider = FutureProvider.autoDispose<List<Sanction>>((ref) => _read(ref).sanctions());
final firstCustomerProvider = FutureProvider.autoDispose<DateTime?>((ref) => _read(ref).firstCustomerOn());
final customerProvider = FutureProvider.autoDispose.family<Customer?, String>((ref, id) => _read(ref).customer(id));
final remindersProvider = FutureProvider.autoDispose.family<List<Reminder>, String?>(
  (ref, customerId) => _read(ref).reminders(customerId: customerId),
);
/// Files of one kind: all those of a customer, or only those of one entry.
final attachmentsProvider = FutureProvider.autoDispose
    .family<List<Attachment>, ({String customerId, String? entryId, AttachmentKind kind})>(
      (ref, q) => _read(ref).attachments(q.customerId, entryId: q.entryId, kind: q.kind),
    );
final customerAuditProvider = FutureProvider.autoDispose.family<List<AuditEntry>, String>(
  (ref, id) => _read(ref).audit(customerId: id),
);
final entryAuditProvider = FutureProvider.autoDispose.family<List<AuditEntry>, String>(
  (ref, id) => _read(ref).audit(entityId: id),
);
final statementProvider = FutureProvider.autoDispose
    .family<Statement, ({String id, DateTime? from, DateTime? to})>(
      (ref, q) => _read(ref).statement(q.id, q.from, q.to),
    );

/// A list that grows as the user scrolls. A refresh reloads the pages already shown.
class PagedState<T> {
  const PagedState(this.rows, this.total, {this.loadingMore = false});
  final List<T> rows;
  final int total;
  final bool loadingMore;
  bool get hasMore => rows.length < total;
}

abstract class PagedNotifier<T> extends AsyncNotifier<PagedState<T>> {
  int _pages = 1;
  Future<PageOf<T>> fetch(Api api, int page);

  @override
  Future<PagedState<T>> build() async {
    final api = _read(ref);
    final results = await Future.wait([for (var i = 0; i < _pages; i++) fetch(api, i)]);
    return PagedState([for (final r in results) ...r.rows], results.first.total);
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || state.isLoading || current.loadingMore || !current.hasMore) return;
    state = AsyncData(PagedState(current.rows, current.total, loadingMore: true));
    try {
      final next = await fetch(ref.read(apiProvider), _pages);
      if (!ref.mounted) return;
      _pages++;
      state = AsyncData(PagedState([...current.rows, ...next.rows], next.total));
    } catch (_) {
      // Keep what is on screen; scrolling again retries.
      if (ref.mounted) state = AsyncData(PagedState(current.rows, current.total));
    }
  }
}

final customersProvider = AsyncNotifierProvider.autoDispose
    .family<CustomersNotifier, PagedState<Customer>, CustomerQuery>(CustomersNotifier.new);

class CustomersNotifier extends PagedNotifier<Customer> {
  CustomersNotifier(this.query);
  final CustomerQuery query;
  @override
  Future<PageOf<Customer>> fetch(Api api, int page) => api.customers(query, page: page);
}

final entriesProvider = AsyncNotifierProvider.autoDispose
    .family<EntriesNotifier, PagedState<LedgerEntry>, EntryQuery>(EntriesNotifier.new);

class EntriesNotifier extends PagedNotifier<LedgerEntry> {
  EntriesNotifier(this.query);
  final EntryQuery query;
  @override
  Future<PageOf<LedgerEntry>> fetch(Api api, int page) => api.entries(query, page: page);
}
