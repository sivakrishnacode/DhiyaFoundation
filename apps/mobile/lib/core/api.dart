import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'files.dart';
import 'format.dart';
import 'models.dart';

/// [month] is yyyy-MM, or empty for all months.
typedef CustomerQuery = ({String search, String month});
typedef EntryQuery = ({String customerId, String type, DateTime? from, DateTime? to});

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
  if (_isDuplicate(e, 'attachments_registration_key')) return 'This customer already has a registration photo. Delete it first.';
  if (e is PostgrestException) {
    return switch (e.code) {
      '23514' => 'Some details are not valid. Check them and try again.',
      '42501' || 'PGRST301' => 'Your session has ended. Sign in again.',
      'P0001' || 'P0002' => e.message,
      _ => 'Something went wrong. Try again.',
    };
  }
  if (e is StorageException) {
    return e.statusCode == '413' ? 'This file is too large. Use files up to 10 MB.' : 'The file could not be sent or opened. Try again.';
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

  Future<void> changePassword(String current, String password) async {
    try {
      await db.auth.signInWithPassword(email: db.auth.currentUser!.email, password: current);
    } on AuthException catch (e) {
      if (e.code == 'invalid_credentials') throw const AppException('Your current password is not correct.');
      rethrow;
    }
    await db.auth.updateUser(UserAttributes(password: password));
  }

  Future<Dashboard> dashboard() async =>
      Dashboard.fromJson(await db.rpc<Map<String, dynamic>>('dashboard_summary'));

  Future<PageOf<Customer>> customers(CustomerQuery q, {int page = 0}) async {
    var query = db.from('customer_balances').select();
    final search = q.search.trim().toLowerCase();
    if (search.isNotEmpty) {
      query = query.ilike('search_text', '%${search.replaceAllMapped(RegExp(r'[\\%_]'), (m) => '\\${m[0]}')}%');
    }
    if (q.month.isNotEmpty) {
      final days = monthDays(q.month);
      query = query.gte('added_on', days.from).lt('added_on', days.to);
    }
    final res = await query
        .order('added_on', ascending: false)
        .order('created_at', ascending: false)
        .order('id', ascending: true)
        .range(page * pageSize, (page + 1) * pageSize - 1)
        .count(CountOption.exact);
    return PageOf([for (final r in res.data) Customer.fromJson(r)], res.count);
  }

  /// The date of the first customer, or null when there are none.
  Future<DateTime?> firstCustomerOn() async {
    final rows = await db.from('customer_balances').select('added_on').order('added_on', ascending: true).limit(1);
    return rows.isEmpty ? null : parseDay(rows.first['added_on'] as String);
  }

  Future<List<FollowUpLoan>> followUps() async => [
    for (final r in await db.from('follow_up_loans').select().order('created_at', ascending: false).order('id', ascending: true))
      FollowUpLoan.fromJson(r),
  ];
  Future<void> createFollowUp(Map<String, Object?> values) => db.from('follow_up_loans').insert(values);
  Future<void> updateFollowUp(String id, Map<String, Object?> values) =>
      db.from('follow_up_loans').update(values).eq('id', id).select('id').single();
  Future<void> deleteFollowUp(String id) => db.from('follow_up_loans').delete().eq('id', id);

  Future<List<Sanction>> sanctions() async => [
    for (final r in await db.from('sanctions').select().order('sanctioned_on', ascending: false).order('created_at', ascending: false).order('id', ascending: true))
      Sanction.fromJson(r),
  ];
  Future<void> createSanction(Map<String, Object?> values) => db.from('sanctions').insert(values);
  Future<void> updateSanction(String id, Map<String, Object?> values) =>
      db.from('sanctions').update(values).eq('id', id).select('id').single();
  Future<void> deleteSanction(String id) => db.from('sanctions').delete().eq('id', id);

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
  /// attempt worked, so that counts as success. Returns the entry's id.
  Future<String> createEntry(Map<String, Object?> values, String requestId) async {
    final table = db.from('transactions');
    try {
      return (await table.insert({...values, 'request_id': requestId}).select('id').single())['id'] as String;
    } on PostgrestException catch (e) {
      if (!_isDuplicate(e, 'transactions_request_key')) rethrow;
      return (await db.from('transactions').select('id').eq('request_id', requestId).single())['id'] as String;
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

  StorageFileApi get _files => db.storage.from('attachments');
  String _path(String customerId, String id) => '${db.auth.currentUser!.id}/$customerId/$id';

  Future<List<Attachment>> attachments(String customerId, {String? entryId, AttachmentKind kind = AttachmentKind.file}) async {
    var query = db.from('attachments').select().eq('customer_id', customerId).eq('kind', kind.value);
    if (entryId != null) query = query.eq('transaction_id', entryId);
    return [for (final r in await query.order('created_at', ascending: false)) Attachment.fromJson(r)];
  }

  /// Safe to repeat: a file or row that an earlier attempt saved counts as success.
  Future<void> uploadAttachment(String customerId, PickedFile f, {String? entryId, AttachmentKind kind = AttachmentKind.file}) async {
    try {
      await _files.uploadBinary(_path(customerId, f.id), f.bytes, fileOptions: FileOptions(contentType: f.mimeType));
    } on StorageException catch (e) {
      if (e.statusCode != '409') rethrow;
    }
    try {
      await db.from('attachments').insert({
        'id': f.id,
        'customer_id': customerId,
        'transaction_id': entryId,
        'kind': kind.value,
        'name': f.name,
        'mime_type': f.mimeType,
        'size_bytes': f.bytes.length,
      });
    } on PostgrestException catch (e) {
      if (!_isDuplicate(e, 'attachments_pkey')) rethrow;
    }
  }

  Future<Uint8List> downloadAttachment(Attachment a) => _files.download(_path(a.customerId, a.id));

  /// A link for opening the file in another app. It stops working after 10 minutes.
  Future<Uri> attachmentUrl(Attachment a) async => Uri.parse(await _files.createSignedUrl(_path(a.customerId, a.id), 600));

  Future<void> deleteAttachment(Attachment a) async {
    await _files.remove([_path(a.customerId, a.id)]);
    await db.from('attachments').delete().eq('id', a.id);
  }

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
  Future<Uint8List> statementPdf(String customerId, ReportKind kind, DateTime? from, DateTime? to) => _webFile(
    '/api/customers/$customerId/statement',
    {
      'kind': kind.name,
      if (from != null) 'from': isoDay(from),
      if (to != null) 'to': isoDay(to),
    },
    'The report could not be created. Try again.',
  );

  /// The Word bill for the customers added in [month] (yyyy-MM).
  Future<Uint8List> billDocx(String month) => _webFile('/api/bill', {'month': month}, 'The bill could not be created. Try again.');

  Future<Uint8List> _webFile(String path, Map<String, String> query, String failure) async {
    if (Config.webUrl.isEmpty) {
      throw const AppException('Downloads need the web address. Build the app with WEB_URL set.');
    }
    final uri = Uri.parse('${Config.webUrl}$path').replace(queryParameters: query);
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
    throw AppException(message ?? failure);
  }
}
