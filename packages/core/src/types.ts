export type TxnType = 'credit' | 'debit';
export type TxnSource = 'entry' | 'payment';
export type PaymentMode = 'cash' | 'upi' | 'bank_transfer' | 'other';
export type ReminderStatus = 'pending' | 'completed' | 'overdue';

export interface Customer {
  id: string;
  code: string;
  name: string;
  mobile: string;
  description: string;
  is_active: boolean;
  /** YYYY-MM-DD: decides the month the customer is listed and billed under. */
  added_on: string;
  registration_name_1: string;
  registration_name_2: string;
  created_at: string;
  updated_at: string;
  total_credit: number;
  total_debit: number;
  total_received: number;
  /** debit - credit. Positive: the customer owes you. Negative: paid in advance. */
  balance: number;
  last_transaction_at: string | null;
}

export interface LedgerEntry {
  id: string;
  customer_id: string;
  type: TxnType;
  source: TxnSource;
  amount: number;
  occurred_at: string;
  payment_mode: PaymentMode | null;
  reference: string | null;
  notes: string;
  created_at: string;
  updated_at: string;
  running_balance: number;
}

/** 'registration' is one photo per customer; 'register_value' can be many. */
export type AttachmentKind = 'file' | 'registration' | 'register_value';

export interface Attachment {
  id: string;
  customer_id: string;
  /** The ledger entry the file was added to, if any. */
  transaction_id: string | null;
  kind: AttachmentKind;
  name: string;
  mime_type: string;
  created_at: string;
}

export interface FollowUpLoan {
  id: string;
  customer_name: string;
  project_name: string;
  loan_amount: number;
  bank: string;
  created_at: string;
}

export interface Sanction {
  id: string;
  /** YYYY-MM-DD */
  sanctioned_on: string;
  reference: string;
  applicant: string;
  co_applicant: string;
  registration_name: string;
  flat: string;
  sanction_amount: number;
  disbursement_amount: number | null;
}

export interface BillRow {
  customer_name: string;
  /** Entry and customer descriptions, which hold the branch, account and RLMS numbers. */
  details: string;
  loan_amount: number;
  sanctioned_at: string;
  disbursed_at: string | null;
}

export interface Reminder {
  id: string;
  customer_id: string;
  customer_name: string;
  customer_mobile: string;
  description: string;
  amount: number | null;
  due_at: string;
  completed_at: string | null;
  created_at: string;
  status: ReminderStatus;
}

export interface Statement {
  customer: Customer;
  business: { name: string; phone: string | null } | null;
  from: string | null;
  to: string | null;
  opening_balance: number;
  total_debit: number;
  total_credit: number;
  total_received: number;
  closing_balance: number;
  entries: LedgerEntry[];
}

export interface DashboardSummary {
  total_customers: number;
  active_customers: number;
  total_credit: number;
  total_debit: number;
  total_outstanding: number;
  total_advance: number;
  payments_received: number;
  pending_customers: number;
  upcoming_reminders: number;
  overdue_reminders: number;
}

export interface AuditEntry {
  id: number;
  entity: 'customer' | 'transaction' | 'reminder';
  entity_id: string;
  action: 'created' | 'updated' | 'deleted';
  old_data: Record<string, unknown> | null;
  new_data: Record<string, unknown> | null;
  created_at: string;
}

export interface Profile {
  id: string;
  business_name: string;
  phone: string | null;
}
