import { strToU8, zipSync } from 'fflate';
import { billDate, loanDetails, monthName, sumAmounts, type BillRow } from '@dhiya/core';

/**
 * The monthly loan bill as a Word file. The document is protected as a form, so only the
 * fields can be filled: the header, date of sourcing and remunerations. Word adds up the
 * remunerations when the cursor leaves a field.
 */
const W = [1850, 1500, 2100, 1700, 1250, 1250, 1450, 1700, 2100]; // twentieths of a point
const FORM_BLANK = '\u2002'.repeat(5);

const esc = (s: string) => s.replace(/[\u0000-\u0008\u000b\u000c\u000e-\u001f]/g, '')
  .replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
const rupees = (n: number) => `Rs.${new Intl.NumberFormat('en-IN', { maximumFractionDigits: 2 }).format(n)}/-`;

type Style = { bold?: boolean; size?: number };
const rPr = ({ bold, size = 20 }: Style) => `<w:rPr>${bold ? '<w:b/>' : ''}<w:sz w:val="${size}"/><w:szCs w:val="${size}"/></w:rPr>`;
const run = (text: string, style: Style = {}) => `<w:r>${rPr(style)}<w:t xml:space="preserve">${esc(text)}</w:t></w:r>`;

let bookmark = 0;
type Field = { name: string; type?: 'regular' | 'number' | 'date' | 'calculated'; format?: string; value?: string; calcOnExit?: boolean } & Style;
function field({ name, type = 'regular', format, value = '', calcOnExit, ...style }: Field): string {
  const id = ++bookmark;
  const p = rPr(style);
  return `<w:bookmarkStart w:id="${id}" w:name="${name}"/><w:r>${p}<w:fldChar w:fldCharType="begin"><w:ffData><w:name w:val="${name}"/>${type === 'calculated' ? '<w:enabled w:val="0"/>' : '<w:enabled/>'}<w:calcOnExit w:val="${calcOnExit ? 1 : 0}"/><w:textInput>${type === 'regular' ? '' : `<w:type w:val="${type}"/>`}${value ? `<w:default w:val="${esc(value)}"/>` : ''}${format ? `<w:format w:val="${format}"/>` : ''}</w:textInput></w:ffData></w:fldChar></w:r>`
    + `<w:r>${p}<w:instrText xml:space="preserve"> FORMTEXT </w:instrText></w:r><w:r>${p}<w:fldChar w:fldCharType="separate"/></w:r>`
    + `<w:r>${p}<w:t xml:space="preserve">${type === 'calculated' ? '0.00' : value ? esc(value) : FORM_BLANK}</w:t></w:r><w:r>${p}<w:fldChar w:fldCharType="end"/></w:r><w:bookmarkEnd w:id="${id}"/>`;
}

const para = (content: string, align = 'center') => `<w:p><w:pPr><w:spacing w:before="40" w:after="40"/><w:jc w:val="${align}"/></w:pPr>${content}</w:p>`;
const cell = (from: number, span: number, content: string, extra = '') =>
  `<w:tc><w:tcPr><w:tcW w:w="${W.slice(from, from + span).reduce((a, b) => a + b, 0)}" w:type="dxa"/>${span > 1 ? `<w:gridSpan w:val="${span}"/>` : ''}${extra}<w:vAlign w:val="center"/></w:tcPr>${para(content)}</w:tc>`;
const row = (cells: string, height: number) => `<w:tr><w:trPr><w:cantSplit/><w:trHeight w:val="${height}"/></w:trPr>${cells}</w:tr>`;

function body(rows: BillRow[], month: string): string {
  bookmark = 0;
  const head: Style = { size: 24 };
  const top = (label: string, name: string, i: number) => row(
    cell(0, 3, run(label, head)) + cell(3, 5, field({ name, ...head })) + cell(8, 1, '', i === 0 ? '<w:vMerge w:val="restart"/>' : '<w:vMerge/>'), 440);
  const columns = ['LOS ID/ RLMS', 'CBS A/C NO', 'Name of the Borrower', 'Loan Limits (Rs. Lacs)', 'Date of Sourcing', 'Date of Sanctions', 'Date of Disbursement', 'Branch Name', 'Remunerations (Rs.)'];
  const lines = rows.map((r, i) => {
    const d = loanDetails(r.details);
    return row([
      run(d.rlms), run(d.account), run(r.customer_name, { bold: true }), run(rupees(r.loan_amount), { bold: true }),
      field({ name: `Sourcing${i + 1}`, type: 'date', format: 'dd-MM-yyyy' }),
      run(billDate(r.sanctioned_at)), run(billDate(r.disbursed_at)), run(d.branch),
      run('Rs. ', { bold: true }) + field({ name: `Rem${i + 1}`, type: 'number', format: '#,##0.00', calcOnExit: true, bold: true }),
    ].map((c, n) => cell(n, 1, c)).join(''), 560);
  });
  const grid = `<w:tblGrid>${W.map((w) => `<w:gridCol w:w="${w}"/>`).join('')}</w:tblGrid>`;
  const props = (borders: string) => `<w:tblPr><w:tblW w:w="${W.reduce((a, b) => a + b, 0)}" w:type="dxa"/><w:jc w:val="center"/>${borders}<w:tblLayout w:type="fixed"/><w:tblCellMar><w:left w:w="70" w:type="dxa"/><w:right w:w="70" w:type="dxa"/></w:tblCellMar></w:tblPr>`;
  const lined = `<w:tblBorders>${['top', 'left', 'bottom', 'right', 'insideH', 'insideV'].map((s) => `<w:${s} w:val="single" w:sz="8" w:space="0" w:color="000000"/>`).join('')}</w:tblBorders>`;
  const total = sumAmounts(rows.map((r) => r.loan_amount));
  // Data rows start at row 7. The bookmark lets the total outside the table refer to its cells.
  return `<w:bookmarkStart w:id="9000" w:name="Bill"/><w:tbl>${props(lined)}${grid}`
    + row(cell(0, 3, run('Bill for the Month of :', head)) + cell(3, 3, field({ name: 'BillMonth', value: monthName(month), ...head })) + cell(6, 2, run('Date', { ...head, bold: true })) + cell(8, 1, field({ name: 'BillDate', type: 'date', format: 'dd-MM-yyyy', ...head })), 440)
    + top('Name of MA', 'NameOfMA', 0) + top('Account Number', 'AccountNumber', 1) + top('Name of the Builder', 'BuilderName', 2) + top('Bill Submitted Through', 'SubmittedThrough', 3)
    + row(columns.map((c, n) => cell(n, 1, run(c, { bold: true }))).join(''), 600)
    + lines.join('') + '</w:tbl><w:bookmarkEnd w:id="9000"/>' + para('')
    + `<w:tbl>${props('')}${grid}${row(cell(0, 3, '') + cell(3, 2, run(rupees(total), { bold: true, size: 24 })) + cell(5, 2, '') + cell(7, 2, run('Rs. ', { bold: true, size: 24 }) + field({ name: 'RemTotal', type: 'calculated', value: `=SUM(Bill I7:I${6 + rows.length})`, format: '#,##0.00', bold: true, size: 24 })), 440)}</w:tbl>`
    + para('') + para('') + para('') + para(run('Signature          ', { bold: true, size: 24 }), 'right');
}

const XML = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n';
const NS = 'xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"';
const REL = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
const TYPE = 'application/vnd.openxmlformats-officedocument.wordprocessingml';

export function renderBill(rows: BillRow[], month: string): Uint8Array {
  const files = {
    '[Content_Types].xml': `<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/word/document.xml" ContentType="${TYPE}.document.main+xml"/><Override PartName="/word/styles.xml" ContentType="${TYPE}.styles+xml"/><Override PartName="/word/settings.xml" ContentType="${TYPE}.settings+xml"/></Types>`,
    '_rels/.rels': `<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="${REL}/officeDocument" Target="word/document.xml"/></Relationships>`,
    'word/_rels/document.xml.rels': `<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="${REL}/styles" Target="styles.xml"/><Relationship Id="rId2" Type="${REL}/settings" Target="settings.xml"/></Relationships>`,
    'word/styles.xml': `<w:styles ${NS}><w:docDefaults><w:rPrDefault><w:rPr><w:rFonts w:ascii="Cambria" w:hAnsi="Cambria" w:eastAsia="Cambria" w:cs="Nirmala UI"/><w:lang w:val="en-IN"/></w:rPr></w:rPrDefault></w:docDefaults><w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/></w:style></w:styles>`,
    'word/settings.xml': `<w:settings ${NS}><w:documentProtection w:edit="forms" w:enforcement="1"/><w:compat><w:compatSetting w:name="compatibilityMode" w:uri="http://schemas.microsoft.com/office/word" w:val="15"/></w:compat></w:settings>`,
    'word/document.xml': `<w:document ${NS}><w:body>${body(rows, month)}<w:sectPr><w:pgSz w:w="16838" w:h="11906" w:orient="landscape"/><w:pgMar w:top="900" w:right="900" w:bottom="900" w:left="900" w:header="450" w:footer="450" w:gutter="0"/></w:sectPr></w:body></w:document>`,
  };
  return zipSync(Object.fromEntries(Object.entries(files).map(([name, xml]) => [name, strToU8(XML + xml)])));
}
