import path from 'node:path';
import { Document, Font, Image, Page, StyleSheet, Text, View, renderToBuffer } from '@react-pdf/renderer';
import {
  REPORTS, balanceLabel, formatDate, formatDateTime, formatMoney, modeLabel, monthlyTotals,
  type LedgerEntry, type ReportKind, type Statement,
} from '@dhiya/core';

const font = (name: string) => path.join(process.cwd(), 'assets/fonts', name);
for (const [family, file] of [['Noto', 'NotoSans'], ['Tamil', 'NotoSansTamil']] as const) {
  Font.register({ family, fonts: [{ src: font(`${file}-Regular.ttf`) }, { src: font(`${file}-Bold.ttf`), fontWeight: 700 }] });
}
const LOGO = path.join(process.cwd(), 'assets/logo.png');
Font.registerHyphenationCallback((word) => [word]);

const C = { ink: '#121c2e', muted: '#55617a', line: '#dce2ec', brand: '#164fa4', credit: '#0f7a4d', debit: '#b93a26', soft: '#f3f5f9' };
const s = StyleSheet.create({
  page: { padding: 36, paddingBottom: 54, fontFamily: ['Noto', 'Tamil'], fontSize: 9, color: C.ink },
  row: { flexDirection: 'row' },
  between: { flexDirection: 'row', justifyContent: 'space-between' },
  bold: { fontWeight: 700 },
  muted: { color: C.muted },
  th: { flexDirection: 'row', backgroundColor: C.brand, color: '#fff', paddingVertical: 6, paddingHorizontal: 6, fontWeight: 700 },
  tr: { flexDirection: 'row', paddingVertical: 6, paddingHorizontal: 6, borderBottomWidth: 0.7, borderBottomColor: C.line },
  box: { flex: 1, backgroundColor: C.soft, borderRadius: 5, padding: 9 },
  footer: { position: 'absolute', bottom: 24, left: 36, right: 36, flexDirection: 'row', justifyContent: 'space-between', color: C.muted, fontSize: 8 },
});

interface Col { head: string; width: number; right?: boolean; cell: (e: LedgerEntry) => string; color?: string }
const amountIf = (type: LedgerEntry['type']) => (e: LedgerEntry) => (e.type === type ? formatMoney(e.amount) : '');
const details = (e: LedgerEntry) =>
  [e.source === 'payment' ? 'Payment received' : '', e.notes, e.reference && `Ref ${e.reference}`].filter(Boolean).join(' · ') || '-';

const LEDGER: Col[] = [
  { head: 'Date', width: 15, cell: (e) => formatDate(e.occurred_at) },
  { head: 'Details', width: 34, cell: details },
  { head: 'Debit', width: 17, right: true, cell: amountIf('debit'), color: C.debit },
  { head: 'Credit', width: 17, right: true, cell: amountIf('credit'), color: C.credit },
  { head: 'Balance', width: 17, right: true, cell: (e) => formatMoney(e.running_balance) },
];
const TRANSACTIONS: Col[] = [
  { head: 'Date and time', width: 25, cell: (e) => formatDateTime(e.occurred_at) },
  { head: 'Type', width: 11, cell: (e) => (e.type === 'credit' ? 'Credit' : 'Debit') },
  { head: 'Mode', width: 15, cell: (e) => modeLabel(e.payment_mode) },
  { head: 'Details', width: 31, cell: details },
  { head: 'Amount', width: 18, right: true, cell: (e) => formatMoney(e.amount) },
];
const PAYMENTS: Col[] = [
  { head: 'Date and time', width: 25, cell: (e) => formatDateTime(e.occurred_at) },
  { head: 'Mode', width: 15, cell: (e) => modeLabel(e.payment_mode) },
  { head: 'Reference / UTR', width: 22, cell: (e) => e.reference ?? '-' },
  { head: 'Notes', width: 20, cell: (e) => e.notes || '-' },
  { head: 'Amount', width: 18, right: true, cell: (e) => formatMoney(e.amount), color: C.credit },
];

function Table({ cols, rows, empty }: { cols: Col[]; rows: LedgerEntry[]; empty: string }) {
  const cell = (c: Col, last: boolean) => ({ width: `${c.width}%`, paddingRight: last ? 0 : 6, textAlign: c.right ? 'right' as const : 'left' as const });
  return (
    <View>
      <View style={s.th} fixed>{cols.map((c, i) => <Text key={c.head} style={cell(c, i === cols.length - 1)}>{c.head}</Text>)}</View>
      {rows.map((e) => (
        <View key={e.id} style={s.tr} wrap={false}>
          {cols.map((c, i) => <Text key={c.head} style={{ ...cell(c, i === cols.length - 1), color: c.color ?? C.ink }}>{c.cell(e)}</Text>)}
        </View>
      ))}
      {rows.length === 0 && <Text style={{ ...s.muted, padding: 14, textAlign: 'center' }}>{empty}</Text>}
    </View>
  );
}
const Box = ({ label, value, color }: { label: string; value: number; color?: string }) => (
  <View style={s.box}><Text style={s.muted}>{label}</Text><Text style={{ ...s.bold, fontSize: 12, marginTop: 3, color: color ?? C.ink }}>{formatMoney(value)}</Text></View>
);

function Report({ data, kind, now }: { data: Statement; kind: ReportKind; now: Date }) {
  const { customer: c, business, entries } = data;
  const title = REPORTS.find((r) => r.kind === kind)!.title;
  // The range end is exclusive, so step back to name the last day included.
  const lastDay = data.to ? new Date(new Date(data.to).getTime() - 1) : now;
  const period = data.from ? `${formatDate(data.from)} to ${formatDate(lastDay)}` : `All entries to ${formatDate(lastDay)}`;
  return (
    <Document title={`${title} - ${c.name}`} author={business?.name}>
      <Page size="A4" style={s.page}>
        <View style={{ ...s.between, borderBottomWidth: 2, borderBottomColor: C.brand, paddingBottom: 12 }}>
          <View style={{ ...s.row, width: '62%', gap: 12, alignItems: 'center' }}>
            <Image src={LOGO} style={{ width: 92 }} />
            <View style={{ flex: 1 }}>
              <Text style={{ ...s.bold, fontSize: 13 }}>{business?.name}</Text>
              {business?.phone && <Text style={s.muted}>{business.phone}</Text>}
            </View>
          </View>
          <View style={{ alignItems: 'flex-end' }}><Text style={{ ...s.bold, fontSize: 12 }}>{title}</Text><Text style={s.muted}>{period}</Text></View>
        </View>
        <View style={{ marginVertical: 14 }}>
          <Text style={{ ...s.bold, fontSize: 12 }}>{c.name}</Text>
          <Text style={s.muted}>{[c.code, c.mobile, c.email].filter(Boolean).join('  ·  ')}</Text>
          {c.address ? <Text style={s.muted}>{c.address}</Text> : null}
        </View>
        <View style={{ ...s.row, gap: 8, marginBottom: 14 }}>
          {kind === 'payments' ? <>
            <Box label="Total received" value={data.total_received} color={C.credit} />
            <Box label="Pending amount" value={Math.max(0, data.closing_balance)} color={C.debit} />
          </> : <>
            <Box label="Opening balance" value={data.opening_balance} />
            <Box label="Total debit" value={data.total_debit} color={C.debit} />
            <Box label="Total credit" value={data.total_credit} color={C.credit} />
            <Box label="Closing balance" value={data.closing_balance} />
          </>}
        </View>
        {kind === 'ledger' && <Table cols={LEDGER} rows={entries} empty="No entries in this period." />}
        {kind === 'transactions' && <Table cols={TRANSACTIONS} rows={entries} empty="No transactions in this period." />}
        {kind === 'payments' && <Table cols={PAYMENTS} rows={entries.filter((e) => e.source === 'payment')} empty="No payments in this period." />}
        {kind === 'summary' && <View>
          <View style={s.th}>{['Month', 'Debit', 'Credit', 'Net'].map((h, i) => <Text key={h} style={{ width: '25%', textAlign: i ? 'right' : 'left' }}>{h}</Text>)}</View>
          {monthlyTotals(entries).map((m) => (
            <View key={m.month} style={s.tr}>
              {[m.month, formatMoney(m.debit), formatMoney(m.credit), formatMoney(m.debit - m.credit)].map((v, i) => <Text key={i} style={{ width: '25%', textAlign: i ? 'right' : 'left' }}>{v}</Text>)}
            </View>
          ))}
        </View>}
        {kind === 'outstanding' && <View style={{ backgroundColor: C.soft, borderRadius: 5, padding: 20, alignItems: 'center' }}>
          <Text style={s.muted}>{data.closing_balance > 0 ? `${c.name} owes ${business?.name}` : data.closing_balance < 0 ? `${c.name} has paid in advance` : 'All dues are settled'}</Text>
          <Text style={{ ...s.bold, fontSize: 24, lineHeight: 1.4, marginTop: 6, color: data.closing_balance > 0 ? C.debit : C.credit }}>{formatMoney(Math.abs(data.closing_balance))}</Text>
          <Text style={{ ...s.muted, marginTop: 4 }}>as of {formatDate(lastDay)}</Text>
        </View>}
        {kind !== 'payments' && kind !== 'outstanding' && <View style={{ ...s.between, marginTop: 12, padding: 9, backgroundColor: C.soft, borderRadius: 5 }} wrap={false}>
          <Text style={s.bold}>{balanceLabel(data.closing_balance) === 'You will get' ? 'Balance due' : balanceLabel(data.closing_balance)}</Text>
          <Text style={s.bold}>{formatMoney(Math.abs(data.closing_balance))}</Text>
        </View>}
        <View style={s.footer} fixed>
          <Text>Generated {formatDateTime(now)}</Text>
          <Text render={({ pageNumber, totalPages }) => `Page ${pageNumber} of ${totalPages}`} />
        </View>
      </Page>
    </Document>
  );
}

export const renderStatement = (data: Statement, kind: ReportKind, now = new Date()) =>
  renderToBuffer(<Report data={data} kind={kind} now={now} />);
