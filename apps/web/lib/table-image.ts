export interface TableImage {
  title: string;
  columns: { label: string; right?: boolean }[];
  rows: string[][];
  total: string[];
}

const PER_IMAGE = 40; // longer lists become several images, so each stays readable
const SCALE = 2, MARGIN = 24, PAD = 12, LINE = 20, MAX_COLUMN = 220;

function wrap(c: CanvasRenderingContext2D, text: string): string[] {
  const lines: string[] = [];
  let line = '';
  for (const word of text.split(/\s+/)) {
    const next = line ? `${line} ${word}` : word;
    if (c.measureText(next).width <= MAX_COLUMN) { line = next; continue; }
    if (line) lines.push(line);
    line = '';
    for (const letter of word) { // a single word wider than the column
      if (c.measureText(line + letter).width > MAX_COLUMN) { lines.push(line); line = ''; }
      line += letter;
    }
  }
  return [...lines, line];
}

function draw(t: TableImage, rows: string[][], last: boolean): Promise<Blob> {
  const canvas = document.createElement('canvas');
  const c = canvas.getContext('2d')!;
  const family = getComputedStyle(document.body).fontFamily;
  const font = (bold: boolean, size = 15) => { c.font = `${bold ? 600 : 400} ${size}px ${family}`; };
  const css = getComputedStyle(document.documentElement);
  const color = (name: string) => css.getPropertyValue(`--color-${name}`).trim();

  const all = [t.columns.map((k) => k.label), ...rows, ...(last ? [t.total] : [])];
  const isBold = (i: number) => i === 0 || (last && i === all.length - 1);
  const cells = all.map((r, i) => { font(isBold(i)); return r.map((text) => wrap(c, text)); });
  const widths = t.columns.map((_, n) => Math.max(...cells.map((r, i) => { font(isBold(i)); return Math.max(...r[n]!.map((l) => c.measureText(l).width)); })) + PAD * 2);
  const heights = cells.map((r) => Math.max(...r.map((l) => l.length)) * LINE + PAD * 2 - 4);
  const sum = (a: number[]) => a.reduce((x, y) => x + y, 0);
  font(true, 20);
  const width = Math.max(sum(widths), c.measureText(t.title).width) + MARGIN * 2, top = 64, height = top + sum(heights) + MARGIN;

  canvas.width = Math.ceil(width * SCALE);
  canvas.height = Math.ceil(height * SCALE);
  c.scale(SCALE, SCALE);
  c.textBaseline = 'middle';
  c.fillStyle = '#fff';
  c.fillRect(0, 0, width, height);
  font(true, 20);
  c.fillStyle = color('ink');
  c.fillText(t.title, MARGIN, 38);
  c.strokeStyle = color('line');
  let y = top;
  cells.forEach((r, i) => {
    let x = MARGIN;
    r.forEach((lines, n) => {
      const w = widths[n]!, h = heights[i]!;
      c.fillStyle = i === 0 ? color('brand') : isBold(i) ? color('brand-soft') : '#fff';
      c.fillRect(x, y, w, h);
      c.strokeRect(x, y, w, h);
      font(isBold(i));
      c.fillStyle = i === 0 ? '#fff' : color('ink');
      const right = t.columns[n]!.right;
      c.textAlign = right ? 'right' : 'left';
      lines.forEach((l, k) => c.fillText(l, right ? x + w - PAD : x + PAD, y + h / 2 + (k - (lines.length - 1) / 2) * LINE));
      x += w;
    });
    y += heights[i]!;
  });
  return new Promise((done, fail) => canvas.toBlob((b) => (b ? done(b) : fail(new Error('The image could not be created. Try again.'))), 'image/png'));
}

/** The whole list as PNG tables, with the total at the end of the last one. */
export async function tableImages(t: TableImage): Promise<Blob[]> {
  await document.fonts.ready;
  const count = Math.ceil(t.rows.length / PER_IMAGE);
  return Promise.all(Array.from({ length: count }, (_, i) => draw(t, t.rows.slice(i * PER_IMAGE, (i + 1) * PER_IMAGE), i === count - 1)));
}
