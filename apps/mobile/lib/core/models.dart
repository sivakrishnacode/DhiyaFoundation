import 'format.dart';

double _d(Object? v) => (v as num? ?? 0).toDouble();
DateTime? _t(Object? v) => v == null ? null : DateTime.parse(v as String);

enum PaymentMode {
  cash('cash', 'Cash'),
  upi('upi', 'UPI'),
  bankTransfer('bank_transfer', 'Bank transfer'),
  other('other', 'Other');

  const PaymentMode(this.value, this.label);
  final String value;
  final String label;
  static PaymentMode? parse(Object? v) => values.where((m) => m.value == v).firstOrNull;
}

enum ReminderStatus { pending, overdue, completed }

/// A date column such as 2026-12-01.
DateTime _day(Object? v) => parseDay(v as String);

class Customer {
  Customer.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      code = j['code'] as String,
      name = j['name'] as String,
      mobile = j['mobile'] as String,
      description = j['description'] as String? ?? '',
      isActive = j['is_active'] as bool,
      addedOn = _day(j['added_on']),
      registrationName1 = j['registration_name_1'] as String? ?? '',
      registrationName2 = j['registration_name_2'] as String? ?? '',
      totalCredit = _d(j['total_credit']),
      totalDebit = _d(j['total_debit']),
      totalReceived = _d(j['total_received']),
      balance = _d(j['balance']);
  final String id, code, name, mobile, description, registrationName1, registrationName2;
  final bool isActive;

  /// Decides the month the customer is listed and billed under.
  final DateTime addedOn;
  final double totalCredit, totalDebit, totalReceived;

  /// debit - credit. Positive: the customer owes you. Negative: paid in advance.
  final double balance;
  double get pending => balance > 0 ? balance : 0;
}

class LedgerEntry {
  LedgerEntry.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      customerId = j['customer_id'] as String,
      isCredit = j['type'] == 'credit',
      isPayment = j['source'] == 'payment',
      amount = _d(j['amount']),
      occurredAt = _t(j['occurred_at'])!,
      mode = PaymentMode.parse(j['payment_mode']),
      reference = j['reference'] as String?,
      notes = j['notes'] as String,
      runningBalance = _d(j['running_balance']);
  final String id, customerId, notes;
  final bool isCredit, isPayment;
  final double amount, runningBalance;
  final DateTime occurredAt;
  final PaymentMode? mode;
  final String? reference;
  String get title => notes.isNotEmpty
      ? notes
      : isPayment
      ? 'Payment received'
      : isCredit
      ? 'You got'
      : 'You gave';
}

class Reminder {
  Reminder.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      customerId = j['customer_id'] as String,
      customerName = j['customer_name'] as String,
      customerMobile = j['customer_mobile'] as String,
      description = j['description'] as String,
      amount = j['amount'] == null ? null : _d(j['amount']),
      dueAt = _t(j['due_at'])!,
      status = ReminderStatus.values.byName(j['status'] as String);
  final String id, customerId, customerName, customerMobile, description;
  final double? amount;
  final DateTime dueAt;
  final ReminderStatus status;
  bool get isDone => status == ReminderStatus.completed;
}

/// [registration] is one photo per customer; [registerValue] can be many.
enum AttachmentKind {
  file('file'),
  registration('registration'),
  registerValue('register_value');

  const AttachmentKind(this.value);
  final String value;
}

/// A loan still being worked on. It is not linked to a customer or the ledger.
class FollowUpLoan {
  FollowUpLoan.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      customerName = j['customer_name'] as String,
      projectName = j['project_name'] as String,
      amount = _d(j['loan_amount']),
      bank = j['bank'] as String,
      createdAt = _t(j['created_at'])!;
  final String id, customerName, projectName, bank;
  final double amount;
  final DateTime createdAt;
}

/// A sanctioned loan. It is not linked to a customer or the ledger.
class Sanction {
  Sanction.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      date = _day(j['sanctioned_on']),
      reference = j['reference'] as String,
      applicant = j['applicant'] as String,
      coApplicant = j['co_applicant'] as String,
      registrationName = j['registration_name'] as String,
      flat = j['flat'] as String,
      amount = _d(j['sanction_amount']),
      disbursement = j['disbursement_amount'] == null ? null : _d(j['disbursement_amount']);
  final String id, reference, applicant, coApplicant, registrationName, flat;
  final DateTime date;
  final double amount;
  final double? disbursement;
}

class Attachment {
  Attachment.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      customerId = j['customer_id'] as String,
      name = j['name'] as String,
      mimeType = j['mime_type'] as String,
      createdAt = _t(j['created_at'])!;
  final String id, customerId, name, mimeType;
  final DateTime createdAt;
  bool get isPdf => mimeType == 'application/pdf';
}

class Statement {
  Statement.fromJson(Map<String, dynamic> j)
    : opening = _d(j['opening_balance']),
      debit = _d(j['total_debit']),
      credit = _d(j['total_credit']),
      received = _d(j['total_received']),
      closing = _d(j['closing_balance']),
      entries = [for (final e in j['entries'] as List) LedgerEntry.fromJson(e as Map<String, dynamic>)];
  final double opening, debit, credit, received, closing;
  final List<LedgerEntry> entries;
}

class Dashboard {
  Dashboard.fromJson(Map<String, dynamic> j)
    : customers = j['total_customers'] as int,
      active = j['active_customers'] as int,
      credit = _d(j['total_credit']),
      debit = _d(j['total_debit']),
      outstanding = _d(j['total_outstanding']),
      advance = _d(j['total_advance']),
      received = _d(j['payments_received']),
      pendingCustomers = j['pending_customers'] as int,
      upcoming = j['upcoming_reminders'] as int,
      overdue = j['overdue_reminders'] as int;
  final int customers, active, pendingCustomers, upcoming, overdue;
  final double credit, debit, outstanding, advance, received;
}

class Profile {
  Profile.fromJson(Map<String, dynamic> j)
    : businessName = j['business_name'] as String,
      phone = j['phone'] as String?;
  final String businessName;
  final String? phone;
}

class AuditEntry {
  AuditEntry.fromJson(Map<String, dynamic> j)
    : entity = j['entity'] as String,
      action = j['action'] as String,
      before = j['old_data'] as Map<String, dynamic>?,
      after = j['new_data'] as Map<String, dynamic>? ?? const {},
      at = _t(j['created_at'])!;
  final String entity, action;
  final Map<String, dynamic>? before;
  final Map<String, dynamic> after;
  final DateTime at;
}

class PageOf<T> {
  const PageOf(this.rows, this.total);
  final List<T> rows;
  final int total;
}

enum ReportKind {
  ledger('Ledger statement'),
  transactions('Transaction report'),
  summary('Credit and debit summary'),
  payments('Payment history'),
  outstanding('Outstanding balance');

  const ReportKind(this.title);
  final String title;
}
