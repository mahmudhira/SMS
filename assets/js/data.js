/* =========================================================================
   SMS – Dummy data + in-browser data layer
   - Base data is generated deterministically (seeded random) so IDs and
     receipt numbers stay stable between page loads.
   - Anything the admin changes (new receipts, adhoc uploads, student edits,
     fee config...) is persisted in localStorage under "sms_*" keys.
   ========================================================================= */
(function (w) {
  'use strict';

  /* ---------- demo clock ---------- */
  const TODAY = new Date(2026, 11, 6);          // 06 Dec 2026
  const YEAR = 2026;
  const CUR_MONTH = TODAY.getMonth();           // 11 = December

  /* ---------- helpers ---------- */
  let seed = 7;
  const rnd = () => (seed = (seed * 9301 + 49297) % 233280) / 233280;
  const pick = a => a[Math.floor(rnd() * a.length)];
  const pad = (n, l = 2) => String(n).padStart(l, '0');
  const sum = (a, f) => a.reduce((t, x) => t + (f ? f(x) : x), 0);

  const store = {
    get(k, d) {
      try { const v = localStorage.getItem('sms_' + k); return v ? JSON.parse(v) : d; }
      catch (e) { return d; }
    },
    set(k, v) { try { localStorage.setItem('sms_' + k, JSON.stringify(v)); } catch (e) { /* ignore */ } }
  };

  /* ---------- master data ---------- */
  const school = store.get('school_v2', {
    name: 'Olympious High School',
    short: 'OH',
    address: 'Purbo Lamapara, Fatullah, Narayanganj',
    phone: '+880 1711-000000',
    email: 'info@olympious.edu.bd',
    eiin: '108234',
    receiptFooter: 'Fees once paid are not refundable. Please preserve this receipt.'
  });

  const months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
  const mShort = months.map(m => m.slice(0, 3));
  const classes = ['Play', 'Nursery', 'KG', 'Class 1', 'Class 2', 'Class 3', 'Class 4', 'Class 5', 'Class 6', 'Class 7', 'Class 8', 'Class 9', 'Class 10'];
  const sections = ['A', 'B'];
  const categories = ['General', 'Sibling', 'Staff Child', 'Freedom Fighter', 'Scholarship'];
  const channels = [
    { id: 'Cash', icon: 'bi-cash-coin', color: '#16A34A' },
    { id: 'Bank', icon: 'bi-bank', color: '#1E3A8A' },
    { id: 'bKash', icon: 'bi-phone', color: '#E2136E' },
    { id: 'Nagad', icon: 'bi-phone-vibrate', color: '#F26722' },
    { id: 'Card', icon: 'bi-credit-card-2-front', color: '#7C3AED' }
  ];

  const baseComponents = [
    { id: 1, code: 'ADM', name: 'Admission Fee', type: 'onetime', months: [], dueDay: 15, lateFine: 0, active: true, desc: 'Charged once when a student is admitted.' },
    { id: 2, code: 'SES', name: 'Session Fee', type: 'periodic', months: [0], dueDay: 31, lateFine: 0, active: true, desc: 'Yearly session charge (January).' },
    { id: 3, code: 'TUI', name: 'Tuition Fee', type: 'monthly', months: [], dueDay: 10, lateFine: 50, active: true, desc: 'Charged for every payable month.' },
    { id: 4, code: 'EXM', name: 'Exam Fee', type: 'periodic', months: [0, 5, 10], dueDay: 20, lateFine: 0, active: true, desc: 'Charged in exam months only (Jan, Jun, Nov).' },
    { id: 5, code: 'ABS', name: 'Absent Fine', type: 'adhoc', months: [], dueDay: 0, lateFine: 0, active: true, desc: 'Per-student fine uploaded by admin.' },
    { id: 6, code: 'PIC', name: 'Picnic Fee', type: 'adhoc', months: [], dueDay: 0, lateFine: 0, active: true, desc: 'Annual picnic contribution.' },
    { id: 7, code: 'OTH', name: 'Other', type: 'adhoc', months: [], dueDay: 0, lateFine: 0, active: true, desc: 'Any other one-off charge. The admin writes the particulars (e.g. Lost library book, ID card).' }
  ];
  const components = store.get('components', baseComponents);
  // older saved component lists: make sure the adhoc "Other" head exists
  if (!components.some(c => c.code === 'OTH')) components.push(Object.assign({}, baseComponents[6], { id: Math.max.apply(null, components.map(c => c.id)) + 1 }));

  /* Fee rules
     scope  'class'    → class-wise default (key = class)
            'category' → all classes of a category (key = category)
            'classcat' → one class + one category (key = 'Class 5|Sibling')
     month  set only for periodic components (0-11), so every charge month
            can have its own amount (e.g. Exam: Jan 500, Jun 300, Nov 1000). */
  const tuitionByClass = [1200, 1300, 1400, 1600, 1700, 1800, 1900, 2000, 2300, 2400, 2500, 2800, 3000];
  const examByBand = i => i <= 7 ? [500, 300, 1000] : i <= 10 ? [700, 500, 1200] : [900, 600, 1500]; // Jan, Jun, Nov
  const baseRules = [];
  classes.forEach((c, i) => {
    baseRules.push({ comp: 1, scope: 'class', key: c, month: null, amount: i >= 11 ? 6000 : 5000 });
    baseRules.push({ comp: 2, scope: 'class', key: c, month: null, amount: 3000 });
    baseRules.push({ comp: 3, scope: 'class', key: c, month: null, amount: tuitionByClass[i] });
    [0, 5, 10].forEach((m, k) => baseRules.push({ comp: 4, scope: 'class', key: c, month: m, amount: examByBand(i)[k] }));
  });
  baseRules.push(
    { comp: 3, scope: 'category', key: 'Staff Child', month: null, amount: 500 },
    { comp: 3, scope: 'category', key: 'Freedom Fighter', month: null, amount: 800 },
    { comp: 3, scope: 'category', key: 'Scholarship', month: null, amount: 0 },
    { comp: 1, scope: 'category', key: 'Sibling', month: null, amount: 2500 },
    { comp: 3, scope: 'classcat', key: 'Class 10|Staff Child', month: null, amount: 1000 },
    { comp: 4, scope: 'classcat', key: 'Class 10|Freedom Fighter', month: 10, amount: 600 }
  );
  const feeRules = store.get('fee_rules_v2', baseRules);
  // periodic components are always configured month-wise: expand any all-month rule into one rule per charge month
  components.filter(c => c.type === 'periodic').forEach(c => {
    feeRules.filter(r => r.comp === c.id && (r.month === null || r.month === undefined)).forEach(r => {
      feeRules.splice(feeRules.indexOf(r), 1);
      (c.months || []).forEach(m => { if (!feeRules.some(x => x.comp === c.id && x.scope === r.scope && x.key === r.key && x.month === m)) feeRules.push(Object.assign({}, r, { month: m })); });
    });
  });

  const baseClassMonths = {};
  classes.forEach(c => { baseClassMonths[c] = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]; });
  baseClassMonths['Class 10'] = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9]; // SSC candidates pay till October
  const classMonths = Object.assign({}, baseClassMonths, store.get('class_months', {}));

  /* ---------- students ---------- */
  const firstNames = {
    M: ['Arif', 'Rahim', 'Tanvir', 'Sakib', 'Nafis', 'Imran', 'Fahim', 'Rafi', 'Siam', 'Mahin', 'Ayaan', 'Zayan', 'Rayhan', 'Tahmid', 'Shihab', 'Adnan', 'Farhan'],
    F: ['Ayesha', 'Nusrat', 'Tasnim', 'Fatema', 'Sadia', 'Maliha', 'Raisa', 'Anika', 'Lamia', 'Nabila', 'Sumaiya', 'Tahsin', 'Jannat', 'Samiha', 'Riya', 'Mehjabin']
  };
  const lastNames = ['Rahman', 'Hossain', 'Ahmed', 'Islam', 'Chowdhury', 'Khan', 'Uddin', 'Sarker', 'Mahmud', 'Haque', 'Kabir', 'Talukder', 'Siddique', 'Alam', 'Karim'];
  const areas = ['Mirpur-10, Dhaka', 'Uttara Sector 7, Dhaka', 'Dhanmondi 27, Dhaka', 'Mohammadpur, Dhaka', 'Banani, Dhaka', 'Pallabi, Dhaka', 'Savar, Dhaka', 'Kafrul, Dhaka'];
  const phone = () => '01' + pick(['3', '5', '6', '7', '8', '9']) + Array.from({ length: 8 }, () => Math.floor(rnd() * 10)).join('');

  const baseStudents = [];
  classes.forEach((cls, ci) => {
    for (let k = 0; k < 6; k++) {
      const g = rnd() < 0.5 ? 'M' : 'F';
      const last = pick(lastNames);
      const first = pick(firstNames[g]);
      const r = rnd();
      const category = r < 0.7 ? 'General' : r < 0.8 ? 'Sibling' : r < 0.88 ? 'Staff Child' : r < 0.95 ? 'Freedom Fighter' : 'Scholarship';
      const isNew = ci === 0 || rnd() < 0.15;
      const admYear = isNew ? YEAR : YEAR - 1 - Math.floor(rnd() * Math.min(Math.max(ci, 1), 6));
      const p = rnd();
      const paidUpTo = p < 0.28 ? 11 : p < 0.55 ? 10 : p < 0.72 ? 8 + Math.floor(rnd() * 2) : p < 0.88 ? 4 + Math.floor(rnd() * 4) : Math.floor(rnd() * 4) - 1;
      const custom = rnd() < 0.08;
      baseStudents.push({
        id: `${YEAR}${pad(ci + 1)}${pad(k + 1)}`,
        name: `${first} ${last}`,
        gender: g === 'M' ? 'Male' : 'Female',
        dob: `${YEAR - 4 - ci}-${pad(1 + Math.floor(rnd() * 12))}-${pad(1 + Math.floor(rnd() * 28))}`,
        blood: pick(['A+', 'B+', 'O+', 'AB+', 'A-', 'O-']),
        cls, section: k < 3 ? 'A' : 'B', roll: (k % 3) + 1,
        category,
        admission: `${admYear}-01-${pad(2 + Math.floor(rnd() * 10))}`,
        status: 'Active',
        guardian: `Md. ${pick(firstNames.M)} ${last}`,
        relation: 'Father',
        phone: phone(),
        email: `${first.toLowerCase()}.${last.toLowerCase()}${k}@mail.com`,
        address: pick(areas),
        payableMode: custom ? 'custom' : 'class',
        payableMonths: custom ? [0, 1, 2, 3, 4, 5, 6, 7, 8] : null,
        feeOverrides: {},
        paidUpTo
      });
    }
  });
  baseStudents[10].feeOverrides = { 3: 1000 };
  baseStudents[45].feeOverrides = { 3: 1800 };

  const savedStudents = store.get('students', {});
  const students = baseStudents.map(s => savedStudents[s.id] ? Object.assign({}, s, savedStudents[s.id]) : s);
  Object.keys(savedStudents).forEach(id => {
    if (!baseStudents.some(s => s.id === id)) students.push(Object.assign({ feeOverrides: {}, paidUpTo: -1 }, savedStudents[id]));
  });
  // migrate: the old "Passed Out" status / class → Inactive (Completed Class 10), class restored from history
  students.forEach(s => {
    if (s.status === 'Passed Out' || s.cls === 'Passed Out') {
      const h = (s.history || []).slice(-1)[0];
      if (s.cls === 'Passed Out' && h) { s.history = s.history.slice(0, -1); Object.assign(s, { cls: h.cls, section: h.section, roll: h.roll, session: +h.year }); }
      Object.assign(s, { status: 'Inactive', inactiveReason: s.inactiveReason || 'Completed Class 10' });
      s.completedYear = s.completedYear || +(s.session || YEAR);
      const all = store.get('students', {}); all[s.id] = s; store.set('students', all);
    }
    if (s.status !== 'Inactive') s.status = 'Active';
  });

  /* ---------- adhoc charges ---------- */
  const baseAdhoc = [];
  let adhocSeq = 0;
  const OTHER_ID = components.find(c => c.code === 'OTH').id;
  baseStudents.forEach((s, i) => {   // seeded from the original (2026) class
    if (classes.indexOf(s.cls) >= 3) baseAdhoc.push({ id: 'A' + (++adhocSeq), comp: 6, sid: s.id, month: 1, amount: 600, remark: 'Annual picnic', batch: 'ADH-001', date: `${YEAR}-02-03` });
    if (rnd() < 0.25) {
      const m = 2 + Math.floor(rnd() * 10);
      baseAdhoc.push({ id: 'A' + (++adhocSeq), comp: 5, sid: s.id, month: m, amount: pick([50, 100, 150, 200]), remark: 'Absent fine', batch: 'ADH-' + pad(2 + Math.floor(m / 3), 3), date: `${YEAR}-${pad(m + 1)}-25` });
    }
    if (i % 9 === 4) baseAdhoc.push({ id: 'A' + (++adhocSeq), comp: OTHER_ID, sid: s.id, month: 8, amount: pick([150, 250, 300]), remark: pick(['ID card replacement', 'Lost library book', 'Science lab breakage']), batch: 'ADH-OTH', date: `${YEAR}-09-12` });
  });
  const adhoc = baseAdhoc.concat(store.get('adhoc', []));
  const baseBatches = [];
  baseAdhoc.forEach(a => {
    let b = baseBatches.find(x => x.batch === a.batch);
    if (!b) baseBatches.push(b = { batch: a.batch, comp: a.comp, cls: a.comp === 6 ? 'Class 1 – Class 10' : 'All Classes', month: a.month, rows: 0, total: 0, date: a.date, by: 'Admin', remark: a.comp === OTHER_ID ? 'Other charges' : a.remark, file: a.comp === 6 ? 'picnic_2026.xlsx' : a.comp === OTHER_ID ? 'manual entry' : 'absent_fine.xlsx' });
    b.rows++; b.total += a.amount;
  });
  const adhocBatches = baseBatches.concat(store.get('adhoc_batches', []));

  /* ---------- fee engine ---------- */
  const comp = id => components.find(c => c.id === +id);

  const monthOf = r => (r.month === undefined || r.month === null || r.month === '') ? null : +r.month;
  /** Find one rule. For periodic months an exact-month rule wins over an all-month rule. */
  function findRule(compId, scope, key, month) {
    const list = feeRules.filter(r => r.comp === +compId && r.scope === scope && r.key === key);
    if (month !== undefined && month !== null) { const x = list.find(r => monthOf(r) === +month); if (x) return x; }
    return list.find(r => monthOf(r) === null);
  }
  /** Amount for a component (and charge month, for periodic) for a student / {cls, category}.
      Priority: Student > Class + Category > Category > Class default. */
  function resolveFee(compId, s, month) {
    compId = +compId;
    if (s.feeOverrides && s.feeOverrides[compId] !== undefined && s.feeOverrides[compId] !== '' && s.feeOverrides[compId] !== null)
      return { amount: +s.feeOverrides[compId], source: 'Student' };
    let r;
    if ((r = findRule(compId, 'classcat', s.cls + '|' + s.category, month))) return { amount: r.amount, source: 'Class + Category' };
    if ((r = findRule(compId, 'category', s.category, month))) return { amount: r.amount, source: 'Category' };
    if ((r = findRule(compId, 'class', s.cls, month))) return { amount: r.amount, source: 'Class Default' };
    return { amount: 0, source: 'Not set' };
  }
  /** Per-month breakdown: periodic → one entry per charge month, others → single entry (month null). */
  function resolveFeeAll(compId, s) {
    const c = comp(compId);
    const ms = c && c.type === 'periodic' ? (c.months || []) : [null];
    return ms.map(m => Object.assign({ month: m }, resolveFee(compId, s, m)));
  }

  function payableMonths(s) {
    return s.payableMode === 'custom' && Array.isArray(s.payableMonths) ? s.payableMonths : (classMonths[s.cls] || []);
  }

  /* Academic session of a student. A promotion moves the student to the next session
     (e.g. Class 5 · 2026 → Class 6 · 2027); the old class is kept in s.history. */
  const sessionOf = s => +(s.session || YEAR);
  const CUR_YM = YEAR * 12 + CUR_MONTH;
  /** The student as they were in a given session (class, section, payable months, overrides). */
  function asOfYear(s, year) {
    if (year === sessionOf(s)) return s;
    const h = (s.history || []).find(x => +x.year === +year);
    return h ? Object.assign({}, s, h) : s;
  }

  /** Charge lines of one session year. Months after "today" are returned with upcoming:true (advance payment). */
  function charges(s, year) {
    year = +(year || sessionOf(s));
    const st = asOfYear(s, year);
    const out = [];
    const pm = payableMonths(st);
    const admYear = +String(s.admission).slice(0, 4);
    const admMonth = +String(s.admission).slice(5, 7) - 1;
    if (admYear > year) return out;
    const inRange = m => admYear < year || m >= admMonth;
    const line = (o, m) => Object.assign(o, { month: m, year, ym: year * 12 + m, upcoming: year * 12 + m > CUR_YM });
    components.forEach(c => {
      if (!c.active || c.type === 'adhoc') return;
      if (c.type === 'onetime') {
        // charged once, in the session the student was admitted for (admSession; e.g. admitted in Dec 2026 for session 2027)
        const amt = resolveFee(c.id, st).amount, admSess = +(s.admSession || admYear), om = admYear === year ? admMonth : 0;
        if (admSess === year && amt > 0) out.push(line({ key: `${c.id}-once`, comp: c.id, period: `One-time · ${mShort[om]} ${year}`, amount: amt }, om));
      } else {
        const list = c.type === 'monthly' ? pm : (c.months || []);
        list.forEach(m => {
          if (!inRange(m)) return;
          const amt = resolveFee(c.id, st, c.type === 'periodic' ? m : null).amount;   // periodic: month-wise amount
          if (amt > 0) out.push(line({ key: `${c.id}-${year}-${m}`, comp: c.id, period: `${months[m]} ${year}`, amount: amt }, m));
        });
      }
    });
    adhoc.filter(a => a.sid === s.id && +(a.year || YEAR) === year).forEach(a => {
      const c = comp(a.comp);
      if (c && c.active) out.push(line({ key: `${a.comp}-${a.id}`, comp: a.comp, period: `${months[a.month]} ${year}`, amount: +a.amount, remark: a.remark }, +a.month));
    });
    const order = components.map(c => c.id);
    return out.sort((a, b) => a.ym - b.ym || order.indexOf(a.comp) - order.indexOf(b.comp));
  }

  /* ---------- receipts ---------- */
  const refGen = ch => (ch === 'Bank' ? 'DBBL-' : ch === 'Card' ? 'POS-' : 'TXN') + Array.from({ length: 8 }, () => '0123456789ABCDEFGHJKLMNPQRSTUVWXYZ'[Math.floor(rnd() * 34)]).join('');
  const chanPick = () => { const c = rnd(); return c < 0.5 ? 'Cash' : c < 0.7 ? 'bKash' : c < 0.82 ? 'Bank' : c < 0.94 ? 'Nagad' : 'Card'; };
  const itemLine = it => ({ key: it.key, comp: it.comp, name: comp(it.comp).name, period: it.period, amount: it.amount });

  const baseReceipts = [];
  baseStudents.forEach(bs => {
    const s = students.find(x => x.id === bs.id);
    const all = charges(s, YEAR).filter(it => !it.upcoming);   // demo history is always the 2026 session
    const byMonth = {};
    all.forEach(it => { if (it.month <= bs.paidUpTo) (byMonth[it.month] = byMonth[it.month] || []).push(it); });
    Object.keys(byMonth).forEach(mk => {
      const m = +mk;
      const day = m === CUR_MONTH ? 1 + Math.floor(rnd() * 6) : 1 + Math.floor(rnd() * 14);
      const channel = chanPick();
      const items = byMonth[m].map(itemLine);
      baseReceipts.push({
        sid: s.id, date: `${YEAR}-${pad(m + 1)}-${pad(day)}T${pad(9 + Math.floor(rnd() * 7))}:${pad(Math.floor(rnd() * 60))}`,
        items, fine: 0, discount: 0, total: sum(items, i => i.amount), channel,
        ref: channel === 'Cash' ? '' : refGen(channel), by: rnd() < 0.6 ? 'Admin' : 'Accounts Officer', remarks: ''
      });
    });
    // some students paid part of the next month
    const next = all.find(it => it.month === bs.paidUpTo + 1);
    if (next && bs.paidUpTo >= 0 && next.month < CUR_MONTH && rnd() < 0.3) {
      const part = Math.round(next.amount / 200) * 100;
      const channel = chanPick();
      baseReceipts.push({
        sid: s.id, date: `${YEAR}-${pad(next.month + 1)}-${pad(Math.min(20, 15 + Math.floor(rnd() * 5)))}T11:20`,
        items: [Object.assign(itemLine(next), { amount: part })], fine: 0, discount: 0, total: part, channel,
        ref: channel === 'Cash' ? '' : refGen(channel), by: 'Admin', remarks: 'Partial payment'
      });
    }
    // a few fees waived at the counter (demo data for the waiver report)
    const wv = all.find(it => it.month === bs.paidUpTo + 2 && it.month < CUR_MONTH);
    if (wv && baseStudents.indexOf(bs) % 11 === 5) {
      const w = Math.round(wv.amount / 2 / 100) * 100 || wv.amount;
      baseReceipts.push({
        sid: s.id, date: `${YEAR}-${pad(wv.month + 1)}-21T12:05`,
        items: [Object.assign(itemLine(wv), { amount: 0, waive: w })], fine: 0, discount: 0, total: 0, channel: 'Waiver', ref: '',
        waiver: w, waiveReason: pick(['Financial hardship', 'Sibling concession', 'Merit / Scholarship', 'Management decision']), waiveNote: 'Approved by Head Teacher', by: 'Admin', remarks: ''
      });
    }
  });
  baseReceipts.sort((a, b) => a.date.localeCompare(b.date));
  baseReceipts.forEach((r, i) => { r.no = `RCP-${YEAR}-${pad(i + 1, 5)}`; });
  // voided receipts stay on record (allReceipts) but are left out of ledgers, collections and reports (receipts)
  const receiptVoids = store.get('receipt_voids', {});
  const allReceipts = baseReceipts.concat(store.get('receipts', [])).sort((a, b) => a.date.localeCompare(b.date));
  const receipts = allReceipts.filter(r => !receiptVoids[r.no]);
  /* ---------- void / reversal log (fees, salary, expenses) ---------- */
  const voidLog = store.get('void_log', []);
  const addVoidLog = e => { voidLog.push(Object.assign({ at: nowStamp() }, e)); store.set('void_log', voidLog); };

  /* ---------- ledger ---------- */
  const ledgerCache = {};
  /**
   * ledger(sid)        → current session: this session's lines up to today + unpaid lines of earlier
   *                      sessions (arrear:true). Paid lines of old sessions are not included.
   *                      .upcoming holds the session's future months (advance payment).
   * ledger(sid, year)  → one session only (payment history of an old session).
   */
  function ledger(sid, year) {
    const ck = sid + '|' + (year || '');
    if (ledgerCache[ck]) return ledgerCache[ck];
    const s = findStudent(sid);
    if (!s) return null;
    const paidMap = {}, waiveMap = {};
    receipts.forEach(r => {
      if (r.sid === sid) r.items.forEach(i => {
        paidMap[i.key] = (paidMap[i.key] || 0) + (+i.amount || 0);
        waiveMap[i.key] = (waiveMap[i.key] || 0) + (+i.waive || 0);
      });
    });
    const build = y => charges(s, y).map(it => {
      const c = comp(it.comp);
      const paid = Math.min(it.amount, paidMap[it.key] || 0);
      const waived = Math.min(it.amount - paid, waiveMap[it.key] || 0);
      const due = it.amount - paid - waived;
      const overdue = due > 0 && !it.upcoming && (it.ym < CUR_YM || (c.dueDay && TODAY.getDate() > c.dueDay));
      const name = c.code === 'OTH' && it.remark ? `${c.name} – ${it.remark}` : c.name;
      const status = due > 0 ? (paid + waived > 0 ? 'Partial' : it.upcoming ? 'Upcoming' : 'Due') : (waived > 0 && !paid ? 'Waived' : 'Paid');
      return Object.assign({}, it, { name, type: c.type, paid, waived, due, overdue, status, remark: c.code === 'OTH' ? '' : it.remark });
    });
    const cur = sessionOf(s);
    const yr = +(year || cur);
    const all = build(yr);
    let items = all.filter(i => !i.upcoming);
    if (!year) {
      const arrears = [].concat(...(s.history || []).filter(h => +h.year < cur).map(h => build(+h.year).filter(i => i.due > 0 && !i.upcoming)))
        .map(i => Object.assign(i, { arrear: true }));
      items = arrears.concat(items);
    }
    return (ledgerCache[ck] = {
      session: cur, year: yr,
      items,
      upcoming: all.filter(i => i.upcoming),
      payable: sum(items, i => i.amount),
      paid: sum(items, i => i.paid),
      waived: sum(items, i => i.waived),
      due: sum(items, i => i.due),
      arrear: sum(items.filter(i => i.arrear), i => i.due),
      dueItems: items.filter(i => i.due > 0)
    });
  }
  const clearLedger = sid => Object.keys(ledgerCache).forEach(k => { if (k.split('|')[0] === sid) delete ledgerCache[k]; });
  /** Sessions a student has (oldest first), e.g. [{year:2026, cls:'Class 5'}, {year:2027, cls:'Class 6'}]. */
  const sessions = s => (s.history || []).map(h => ({ year: +h.year, cls: h.cls, section: h.section })).concat([{ year: sessionOf(s), cls: s.cls, section: s.section, current: true }]);

  function findStudent(id) {
    id = String(id || '').trim();
    return students.find(s => s.id === id);
  }

  /* ---------- writers ---------- */
  function nowStamp() {
    const n = new Date();
    return `${YEAR}-${pad(CUR_MONTH + 1)}-${pad(TODAY.getDate())}T${pad(n.getHours())}:${pad(n.getMinutes())}`;
  }
  function saveStudent(obj) {
    const all = store.get('students', {});
    all[obj.id] = obj;
    store.set('students', all);
    clearLedger(obj.id);   // class / category / months may have changed
  }
  function addReceipt(r) {
    const extra = store.get('receipts', []);
    r.no = `RCP-${YEAR}-${pad(allReceipts.length + 1, 5)}`;
    r.date = nowStamp();
    extra.push(r);
    store.set('receipts', extra);
    receipts.push(r); allReceipts.push(r);
    clearLedger(r.sid);
    return r;
  }
  /** Void (cancel) a fee receipt paid by mistake: its fees become due again. The receipt is kept, marked VOID. */
  function voidReceipt(no, reason, note, by) {
    const i = receipts.findIndex(r => r.no === no);
    if (i < 0) return null;
    const r = receipts[i];
    receiptVoids[no] = { reason, note: note || '', by: by || 'Admin', at: nowStamp() };
    store.set('receipt_voids', receiptVoids);
    receipts.splice(i, 1);
    clearLedger(r.sid);
    const s = findStudent(r.sid);
    addVoidLog({ type: 'Fee receipt', ref: no, party: s ? `${s.name} (${s.id})` : r.sid, amount: r.total, waiver: r.waiver || 0, date: r.date.slice(0, 10), reason, note: note || '', by: by || 'Admin', detail: r.items.map(x => x.name + ' ' + x.period).join(', ') });
    return r;
  }
  function addAdhoc(rows, meta) {
    const extra = store.get('adhoc', []);
    const batches = store.get('adhoc_batches', []);
    const batch = 'ADH-' + pad(adhocBatches.length + 1, 3);
    rows.forEach((r, i) => {
      const a = { id: 'X' + Date.now().toString(36) + i, comp: +meta.comp, sid: r.sid, year: +(meta.year || YEAR), month: +meta.month, amount: +r.amount, remark: r.remark || meta.remark || '', batch, date: nowStamp().slice(0, 10) };
      extra.push(a); adhoc.push(a);
      clearLedger(r.sid);
    });
    const b = { batch, comp: +meta.comp, cls: meta.cls, month: +meta.month, rows: rows.length, total: sum(rows, r => +r.amount), date: nowStamp().slice(0, 10), by: 'Admin', remark: meta.remark || '', file: meta.file || 'manual entry' };
    batches.push(b); adhocBatches.push(b);
    store.set('adhoc', extra);
    store.set('adhoc_batches', batches);
    return b;
  }
  /** Bulk add: assigns IDs class-wise, saves and returns the created students. */
  function addStudents(list) {
    const all = store.get('students', {});
    const created = list.map(o => {
      const st = Object.assign({ status: 'Active', relation: 'Father', payableMode: 'class', payableMonths: null, feeOverrides: {}, paidUpTo: -1, admission: `${YEAR}-${pad(CUR_MONTH + 1)}-${pad(TODAY.getDate())}` }, o);
      st.session = +(st.session || YEAR);     // admission session: current year or the next one
      st.admSession = st.session;
      st.id = st.id || nextStudentId(st.cls, st.session);
      all[st.id] = st;
      students.push(st);
      return st;
    });
    store.set('students', all);
    return created;
  }
  /** All waived lines across receipts (for the waiver report). */
  function waivers() {
    const out = [];
    receipts.forEach(r => r.items.forEach(i => { if (+i.waive > 0) out.push({ no: r.no, date: r.date, sid: r.sid, comp: i.comp, name: i.name, period: i.period, amount: +i.waive, reason: r.waiveReason || '', note: r.waiveNote || '', by: r.by }); }));
    return out;
  }
  const saveComponents = arr => store.set('components', arr);
  const saveFeeRules = arr => store.set('fee_rules_v2', arr);
  const saveClassMonths = obj => store.set('class_months', obj);
  const saveSchool = obj => store.set('school_v2', obj);
  const promotions = store.get('promotions', []);
  function addPromotions(list) {
    list.forEach(p => promotions.push(p));
    store.set('promotions', promotions);
  }
  /** Promote: archive this session's class in history, move to the next class and the next session.
      Payable months switch to the new class default for the new year; student fee overrides are reset. */
  function promote(sid, to) {
    const s = findStudent(sid);
    if (!s) return null;
    const year = sessionOf(s);
    s.history = (s.history || []).concat([{ year, cls: s.cls, section: s.section, roll: s.roll, category: s.category, payableMode: s.payableMode, payableMonths: s.payableMonths, feeOverrides: s.feeOverrides || {} }]);
    s.cls = to;
    s.session = year + 1;
    s.payableMode = 'class'; s.payableMonths = null; s.feeOverrides = {};
    saveStudent(s);
    clearLedger(sid);
    return s;
  }
  const FINAL_CLASS = classes[classes.length - 1];
  const nextClass = cls => classes[classes.indexOf(cls) + 1] || null;   // null after the final class (Class 10)
  const inactiveReasons = ['Completed Class 10', 'Transferred', 'Left school', 'Long absence', 'Other'];
  const isActive = s => (s.status || 'Active') !== 'Inactive';
  /** Mark a student Inactive. Records, dues and payment history are kept. */
  function setInactive(sid, reason, note) {
    const s = findStudent(sid);
    if (!s) return null;
    Object.assign(s, { status: 'Inactive', inactiveReason: reason || 'Other', inactiveNote: note || '', inactiveDate: `${YEAR}-${pad(CUR_MONTH + 1)}-${pad(TODAY.getDate())}` });
    if (reason === 'Completed Class 10') s.completedYear = sessionOf(s);
    saveStudent(s);
    return s;
  }
  /** Class 10 complete → Inactive (class & session stay as they were). */
  const complete = (sid, note) => setInactive(sid, 'Completed Class 10', note);
  function reactivate(sid) {
    const s = findStudent(sid);
    if (!s) return null;
    s.status = 'Active'; delete s.inactiveReason; delete s.inactiveNote; delete s.inactiveDate; delete s.completedYear;
    saveStudent(s);
    return s;
  }
  function reset() {
    Object.keys(localStorage).filter(k => k.indexOf('sms_') === 0).forEach(k => localStorage.removeItem(k));
  }
  function nextStudentId(cls, year) {
    const ci = classes.indexOf(cls) + 1;
    const prefix = `${year || YEAR}${pad(ci)}`;
    const nums = students.filter(s => s.id.indexOf(prefix) === 0).map(s => +s.id.slice(prefix.length));
    return prefix + pad((nums.length ? Math.max.apply(null, nums) : 0) + 1);
  }

  w.SMS = {
    TODAY, YEAR, CUR_MONTH, school, waiveReasons: ['Financial hardship', 'Sibling concession', 'Merit / Scholarship', 'Staff concession', 'Management decision', 'Late admission', 'Other'], months, mShort, classes, sections, categories, channels,
    components, comp, feeRules, classMonths, students, adhoc, adhocBatches, receipts, promotions,
    findStudent, payableMonths, resolveFee, resolveFeeAll, findRule, charges, ledger, sum, pad,
    receiptsOf: sid => receipts.filter(r => r.sid === sid),
    findReceipt: no => allReceipts.find(r => r.no === no),
    receiptVoid: no => receiptVoids[no] || null,
    voidedReceipts: () => allReceipts.filter(r => receiptVoids[r.no]),
    allReceiptsOf: sid => allReceipts.filter(r => r.sid === sid), voidReceipt, voidLog, addVoidLog, allReceipts,
    saveStudent, addStudents, waivers, addReceipt, addAdhoc, saveComponents, saveFeeRules, saveClassMonths, saveSchool,
    addPromotions, promote, FINAL_CLASS, inactiveReasons, isActive, setInactive, complete, reactivate, sessionOf, sessions, nextClass, nextStudentId, store, reset
  };
})(window);
