// Reads marks from the text of a school report PDF.
// This is a best-effort reader: it works on PDFs that contain real text (not scanned photos), and
// the student always checks and corrects the rows before saving. The database then runs the
// integrity checks (pkg_reports.check_integrity).
import pdfParse from 'pdf-parse/lib/pdf-parse.js';

const MAX_BYTES = 5 * 1024 * 1024;

// Lines that look like "Name 78" but are not subjects
const NOT_A_SUBJECT =
  /\b(term|year|class|total|average|mean|position|rank|aggregate|conduct|page|date|grade|student|name|school|signature|remark|comment|percentage|out of|marks?|score|class size|number|age|sex)\b/i;

export const parseMarks = (text) => {
  const marks = [];
  const lines = text.split(/\r?\n/).map((l) => l.replace(/\s+/g, ' ').trim()).filter(Boolean);

  for (const line of lines) {
    const m = line.match(/^([A-Za-z][A-Za-z .&'()\/-]{1,45}?)[\s:.\-–]+([\d.\s/%]+)$/);
    if (!m) continue;
    const subject = m[1].replace(/[\s.:\-–]+$/, '').trim();
    if (subject.length < 3 || NOT_A_SUBJECT.test(subject)) continue;

    const rest = m[2].trim();
    let mark;
    let max = 100;
    const fraction = rest.match(/(\d{1,3}(?:\.\d{1,2})?)\s*\/\s*(\d{1,3})/);
    if (fraction) {
      mark = parseFloat(fraction[1]);
      max = parseFloat(fraction[2]);
    } else {
      const numbers = rest.match(/\d{1,3}(?:\.\d{1,2})?/g);
      if (!numbers) continue;
      mark = parseFloat(numbers[numbers.length - 1]); // last column is normally the total
    }
    if (Number.isNaN(mark) || Number.isNaN(max)) continue;
    marks.push({ subject, mark, max });
  }
  return marks;
};

export const guessDetails = (text) => {
  const avg = text.match(/(?:average|mean|percentage|overall)[^\d\n]{0,25}(\d{1,3}(?:\.\d+)?)\s*%?/i);
  const klass = text.match(/\b([SL])\s?([1-6])\b/i);
  const year = text.match(/\b(20\d{2})\b/);
  const term = text.match(/term\s*([1-3])\b/i) || text.match(/\b([1-3])(?:st|nd|rd)\s*term\b/i);

  const statedAverage = avg ? parseFloat(avg[1]) : null;
  return {
    statedAverage: statedAverage !== null && statedAverage <= 100 ? statedAverage : null,
    classLevel: klass ? `${klass[1].toUpperCase()}${klass[2]}` : null,
    schoolYear: year ? parseInt(year[1], 10) : null,
    term: term ? parseInt(term[1], 10) : null
  };
};

export const extractFromPdf = async (base64) => {
  const buffer = Buffer.from(base64, 'base64');
  if (buffer.length === 0) {
    const err = new Error('The file is empty');
    err.status = 400;
    throw err;
  }
  if (buffer.length > MAX_BYTES) {
    const err = new Error('The PDF is larger than 5 MB');
    err.status = 400;
    throw err;
  }
  if (buffer.slice(0, 5).toString('latin1') !== '%PDF-') {
    const err = new Error('This file is not a PDF');
    err.status = 400;
    throw err;
  }

  const parsed = await pdfParse(buffer);
  const text = parsed.text || '';
  const marks = parseMarks(text);
  return {
    marks,
    ...guessDetails(text),
    textFound: text.trim().length > 0,
    warning:
      text.trim().length === 0
        ? 'No readable text was found. This looks like a scanned picture, so please type the marks yourself.'
        : marks.length === 0
          ? 'No subject marks could be recognised. Please type the marks yourself.'
          : null
  };
};
