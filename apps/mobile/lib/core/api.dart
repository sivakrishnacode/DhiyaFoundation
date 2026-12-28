import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'format.dart';
import 'models.dart';

typedef CustomerQuery = ({String search, String status, String balance, String sort});
typedef EntryQuery = ({String customerId, String type, bool paymentsOnly, DateTime? from, DateTime? to});

class AppException implements Exception {
  const AppException(this.message);
  final String message;
}

bool _isDuplicate(Object e, String constraint) =>
    e is PostgrestException && e.code == '23505' && '${e.message} ${e.details}'.contains(constraint);

String friendlyError(Object e) {
  if (e is AppException) return e.message;
  if (_isDuplicate(e, 'customers_owner_mobile_key')) return 'Another customer already uses this mobile number.';
  if (_isDuplicate(e, 'transactions_reference_key')) return 'This reference / UTR number is already recorded.';
  if (e is PostgrestException) {
    return switch (e.code) {
      '23514' => 'Some details are not valid. Check them and try again.',
      '42501' || 'PGRST301' => 'Your session has ended. Sign in again.',
      'P0001' || 'P0002' => e.message,
      _ => 'Something went wrong. Try again.',
    };
  }
  if (e is AuthRetryableFetchException || e is http.ClientException) return _offline;
  if (e is AuthException) return e.message;
  if (RegExp('SocketException|TimeoutException|HandshakeException').hasMatch('$e')) return _offline;
  return 'Something went wrong. Try again.';
}

const _offline = 'No connection to the server. Check your internet and try again.';

/// Mirrors packages/core/src/api.ts. Balances, statements and authorization live
/// in the database, so this class only sends and reads rows.
class Api {
  Api(this.db);
  final SupabaseClient db;
  static const pageSize = 20;

  Future<Profile> profile() async =>
      Profile.fromJson(await db.from('profiles').select('business_name,phone').single());
  Future<void> updateProfile(String name, String? phone) =>
      db.from('profiles').update({'business_name': name, 'phone': phone}).eq('id', db.auth.currentUser!.id);

  Future<Dashboard> dashboard() async =>
      Dashboard.fromJson(await db.rpc<Map<String, dynamic>>('dashboard_summary'));

  Future<PageOf<Customer>> customers(CustomerQuery q, {int page = 0}) async {
    var query = db.from('customer_balances').select();
    final search = q.search.trim().toLowerCase();
    if (search.isNotEmpty) {
      query = query.ilike('search_text', '%${search.replaceAllMapped(RegExp(r'[\\%_]'), (m) => '\\${m[0]}')}%');
    }
    if (q.status != 'all') query = query.eq('is_active', q.status == 'active');
    query = switch (q.balance) {
      'due' => query.gt('balance', 0),
      'advance' => query.lt('balance', 0),
      'settled' => query.eq('balance', 0),
      _ => query,
    };
    final (column, ascending) = switch (q.sort) {
      'name' => ('name', true),
      'balance' => ('balance', false),
      _ => ('created_at', false),
    };
    final res = await query
        .order(column, ascending: ascending)
        .order('id', ascending: true)
        .range(page * pageSize, (page + 1) * pageSize - 1)
        .count(CountOption.exact);
    return PageOf([for (final r in res.data) Customer.fromJson(r)], res.count);
  }

  Future<Customer?> customer(String id) async {
    final row = await db.from('customer_balances').select().eq('id', id).maybeSingle();
    return row == null ? null : Customer.fromJson(row);
  }

  Future<String> createCustomer(Map<String, Object?> values) async =>
      (await db.from('customers').insert(values).select('id').single())['id'] as String;
  Future<void> updateCustomer(String id, Map<String, Object?> values) =>
      db.from('customers').update(values).eq('id', id).select('id').single();
  Future<void> deleteCustomer(String id) => db.rpc<void>('delete_customer', params: {'p_id': id});

  Future<PageOf<LedgerEntry>> entries(EntryQuery q, {int page = 0}) async {
    var query = db.from('ledger_entries').select().eq('customer_id', q.customerId);
    if (q.type != 'all') query = query.eq('type', q.type);
    if (q.paymentsOnly) query = query.eq('source', 'payment');
    if (q.from != null) query = query.gte('occurred_at', startOfDay(q.from!).toIso8601String());
    if (q.to != null) query = query.lt('occurred_at', endOfDay(q.to!).toIso8601String());
    final res = await query
        .order('occurred_at', ascending: false)
        .order('created_at', ascending: false)
        .order('id', ascending: false)
        .range(page * pageSize, (page + 1) * pageSize - 1)
        .count(CountOption.exact);
    return PageOf([for (final r in res.data) LedgerEntry.fromJson(r)], res.count);
  }

  /// [requestId] is fixed per form. If a retry finds it already saved, the first
  /// attempt worked, so that counts as success.
  Future<void> createEntry(Map<String, Object?> values, String requestId) async {
    try {
      await db.from('transactions').insert({...values, 'request_id': requestId});
    } on PostgrestException catch (e) {
      if (!_isDuplicate(e, 'transactions_request_key')) rethrow;
    }
  }

  Future<void> updateEntry(String id, Map<String, Object?> values) =>
      db.from('transactions').update(values).eq('id', id).select('id').single();
  Future<void> deleteEntry(String id) => db.rpc<void>('delete_transaction', params: {'p_id': id});

  Future<List<Reminder>> reminders({String? customerId}) async {
    var query = db.from('reminder_items').select();
    if (customerId != null) query = query.eq('customer_id', customerId);
    final rows = await query.order('due_at', ascending: true).order('id', ascending: true).limit(200);
    return [for (final r in rows) Reminder.fromJson(r)];
  }

  Future<void> createReminder(Map<String, Object?> values) => db.from('reminders').insert(values);
  Future<void> updateReminder(String id, Map<String, Object?> values) =>
      db.from('reminders').update(values).eq('id', id).select('id').single();
  Future<void> deleteReminder(String id) => db.rpc<void>('delete_reminder', params: {'p_id': id});

  Future<Statement> statement(String customerId, DateTime? from, DateTime? to) async => Statement.fromJson(
    await db.rpc<Map<String, dynamic>>(
      'customer_statement',
      params: {
        'p_customer_id': customerId,
        'p_from': from == null ? null : startOfDay(from).toIso8601String(),
        'p_to': to == null ? null : endOfDay(to).toIso8601String(),
      },
    ),
  );

  Future<List<AuditEntry>> audit({String? customerId, String? entityId}) async {
    var query = db.from('audit_log').select('entity,action,old_data,new_data,created_at');
    if (customerId != null) query = query.eq('customer_id', customerId);
    if (entityId != null) query = query.eq('entity_id', entityId);
    return [for (final r in await query.order('id', ascending: false).limit(100)) AuditEntry.fromJson(r)];
  }

  /// The web app renders the PDF, so both apps produce identical statements.
  Future<Uint8List> statementPdf(String customerId, ReportKind kind, DateTime? from, DateTime? to) async {
    if (Config.webUrl.isEmpty) {
      throw const AppException('PDF export needs the web address. Build the app with WEB_URL set.');
    }
    final uri = Uri.parse('${Config.webUrl}/api/customers/$customerId/statement').replace(
      queryParameters: {
        'kind': kind.name,
        if (from != null) 'from': isoDay(from),
        if (to != null) 'to': isoDay(to),
      },
    );
    var session = db.auth.currentSession;
    if (session != null && session.isExpired) session = (await db.auth.refreshSession()).session;
    final res = await http
        .get(uri, headers: {'Authorization': 'Bearer ${session?.accessToken}'})
        .timeout(const Duration(seconds: 60));
    if (res.statusCode == 200) return res.bodyBytes;
    String? message;
    try {
      message = (jsonDecode(res.body) as Map<String, dynamic>)['error'] as String?;
    } on FormatException {
      // Not our JSON error shape, for example a proxy page.
    }
    throw AppException(message ?? 'The report could not be created. Try again.');
  }
}
