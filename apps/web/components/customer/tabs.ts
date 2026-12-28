export const TABS = [
  ['details', 'Personal details'], ['ledger', 'Ledger'], ['transactions', 'Transactions'],
  ['payments', 'Payments'], ['reminders', 'Reminders'], ['reports', 'Reports'],
] as const;
export type Tab = (typeof TABS)[number][0];
export const isTab = (v: unknown): v is Tab => TABS.some(([key]) => key === v);
