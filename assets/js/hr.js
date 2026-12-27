/* =========================================================================
   SMS – Staff, salary, expenditure, attendance and user accounts.
   Extends window.SMS. Seeded demo data is deterministic; changes are kept in
   localStorage ("sms_*") like the rest of the app.
   ========================================================================= */
(function (w) {
  'use strict';
  const S = w.SMS;
  const { store, pad, sum, YEAR, TODAY, CUR_MONTH } = S;

  let seed = 31;
  const rnd = () => (seed = (seed * 9301 + 49297) % 233280) / 233280;
  const pick = a => a[Math.floor(rnd() * a.length)];
  const iso = d => `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
  const TODAY_ISO = iso(TODAY);
  const nowStamp = () => `${TODAY_ISO}T${pad(new Date().getHours())}:${pad(new Date().getMinutes())}`;
  const ymKey = (y, m) => `${y}-${pad(m + 1)}`;                      // "2026-11"
  const ymLabel = k => { const [y, m] = k.split('-'); return `${S.months[+m - 1]} ${y}`; };
  const monthEnd = k => { const [y, m] = k.split('-').map(Number); return iso(new Date(y, m, 0)); };

  /* ---------- staff ---------- */
  const designations = store.get('designations', ['Teacher', 'Accountant', 'Manager', 'Peon', 'Guard', 'Other']);
  const saveDesignations = a => { designations.splice(0, designations.length, ...a); store.set('designations', a); };
  const subjects = ['Bangla', 'English', 'Mathematics', 'Science', 'Social Science', 'ICT', 'Religion', 'Physical Education'];

  const staffSeed = [
    ['Rahima Akter', 'Teacher', 'F', 'Bangla', 22000, '2019-01-05'], ['Kamrul Hasan', 'Teacher', 'M', 'Mathematics', 25000, '2018-03-01'],
    ['Shirin Sultana', 'Teacher', 'F', 'English', 24000, '2020-02-10'], ['Mizanur Rahman', 'Teacher', 'M', 'Science', 23000, '2021-01-03'],
    ['Farhana Yasmin', 'Teacher', 'F', 'Social Science', 20000, '2022-07-01'], ['Tanvir Ahmed', 'Teacher', 'M', 'ICT', 21000, '2023-01-08'],
    ['Nasima Begum', 'Teacher', 'F', 'Religion', 18000, '2017-01-02'], ['Jahid Hossain', 'Teacher', 'M', 'Physical Education', 17000, '2024-02-01'],
    ['Abdul Karim', 'Accountant', 'M', '', 26000, '2016-05-01'], ['Selina Parvin', 'Manager', 'F', '', 35000, '2015-01-01'],
    ['Md. Rafiq', 'Peon', 'M', '', 9000, '2018-06-01'], ['Hasina Khatun', 'Peon', 'F', '', 8500, '2021-09-01'],
    ['Md. Alamgir', 'Guard', 'M', '', 10000, '2020-01-01']
  ];
  const baseStaff = staffSeed.map((r, i) => {
    const raise = i % 3 !== 2;                                  // two of three got a raise from July 2026
    const salaries = [{ amount: r[4], effective: r[5], note: 'Joining salary' }];
    if (raise) salaries.push({ amount: Math.round(r[4] * 1.1 / 500) * 500, effective: `${YEAR}-07-01`, note: 'Annual increment' });
    return {
      id: 'EMP-' + pad(i + 1, 3), name: r[0], designation: r[1], gender: r[2] === 'M' ? 'Male' : 'Female', subject: r[3],
      phone: '017' + String(20000000 + i * 3456789).slice(0, 8), email: r[0].toLowerCase().replace(/[^a-z]+/g, '.').replace(/^\.|\.$/g, '') + '@olympious.edu.bd',
      classTeacherOf: ['Class 5|A', 'Class 10|A', 'Class 3|A', 'Class 7|B', 'Class 1|A', 'Class 8|A', 'KG|A', ''][i] || '',
      joinDate: r[5], status: 'Active', address: pick(['Mirpur, Dhaka', 'Uttara, Dhaka', 'Mohammadpur, Dhaka', 'Dhanmondi, Dhaka']), salaries
    };
  });
  const savedStaff = store.get('staff', {});
  const staff = baseStaff.map(s => savedStaff[s.id] ? Object.assign({}, s, savedStaff[s.id]) : s);
  Object.keys(savedStaff).forEach(id => { if (!baseStaff.some(s => s.id === id)) staff.push(savedStaff[id]); });
  const findStaff = id => staff.find(s => s.id === id);
  function saveStaff(o) {
    const all = store.get('staff', {}); all[o.id] = o; store.set('staff', all);
    const i = staff.findIndex(s => s.id === o.id);
    if (i < 0) staff.push(o); else staff[i] = o;
    return o;
  }
  const nextStaffId = () => 'EMP-' + pad(Math.max(0, ...staff.map(s => +s.id.slice(4))) + 1, 3);
  /** Salary in effect on a date (the revision with the latest effective date on or before it). */
  function salaryOn(s, dateISO) {
    const list = (s.salaries || []).filter(x => x.effective <= dateISO).sort((a, b) => a.effective.localeCompare(b.effective));
    return list.length ? list[list.length - 1] : null;
  }
  /** Salary for a month = the revision in effect on the last day of that month. */
  const salaryForMonth = (s, key) => salaryOn(s, monthEnd(key));
  const currentSalary = s => salaryOn(s, TODAY_ISO) || (s.salaries || [])[0] || null;

  /* ---------- expenditure ---------- */
  const expenseCats = store.get('expense_cats', ['Salary', 'Utility Bill', 'Tea / Snacks', 'Stationery', 'Maintenance', 'Transport', 'Rent', 'Event', 'Other']);
  const saveExpenseCats = a => { expenseCats.splice(0, expenseCats.length, ...a); store.set('expense_cats', a); };
  const expChannels = ['Cash', 'Bank', 'bKash', 'Nagad', 'Cheque'];

  const baseSalary = [], baseExpenses = [];
  let expSeq = 0;
  const expId = () => `EXP-${YEAR}-${pad(++expSeq, 4)}`;
  for (let m = 0; m < CUR_MONTH; m++) {                    // Jan .. Nov 2026 salaries already paid
    const key = ymKey(YEAR, m), payDate = iso(new Date(YEAR, m + 1, 3));
    baseStaff.forEach(s => {
      if (s.joinDate > monthEnd(key)) return;
      const sal = salaryForMonth(s, key);
      if (!sal) return;
      const bonus = m === 3 || m === 5 ? Math.round(sal.amount / 2) : 0;   // festival bonus in Apr & Jun
      const id = `SAL-${key}-${s.id}`, eid = expId();
      baseSalary.push({ id, staffId: s.id, month: key, basic: sal.amount, bonus, deduction: 0, net: sal.amount + bonus, date: payDate, channel: s.designation === 'Peon' || s.designation === 'Guard' ? 'Cash' : 'Bank', expenseId: eid, by: 'Admin User' });
      baseExpenses.push({ id: eid, date: payDate, category: 'Salary', amount: sal.amount + bonus, remarks: `Salary ${ymLabel(key)} – ${s.name} (${s.designation})${bonus ? ' incl. festival bonus' : ''}`, channel: s.designation === 'Peon' || s.designation === 'Guard' ? 'Cash' : 'Bank', voucher: '', by: 'Admin User', salaryId: id, auto: true });
    });
  }
  for (let m = 0; m <= CUR_MONTH; m++) {
    const d = day => iso(new Date(YEAR, m, day));
    if (m < CUR_MONTH || TODAY.getDate() >= 5) {
      baseExpenses.push({ id: expId(), date: d(5), category: 'Utility Bill', amount: 6500 + Math.floor(rnd() * 30) * 100, remarks: `Electricity bill – ${S.months[m]}`, channel: 'Bank', voucher: 'DESCO-' + pad(m + 1) + YEAR, by: 'Abdul Karim' });
      baseExpenses.push({ id: expId(), date: d(5), category: 'Utility Bill', amount: 1500, remarks: `Internet bill – ${S.months[m]}`, channel: 'bKash', voucher: '', by: 'Abdul Karim' });
    }
    if (m < CUR_MONTH) baseExpenses.push({ id: expId(), date: d(10), category: 'Utility Bill', amount: 1200 + Math.floor(rnd() * 8) * 100, remarks: `Water bill – ${S.months[m]}`, channel: 'Cash', voucher: '', by: 'Abdul Karim' });
    const last = m === CUR_MONTH ? TODAY.getDate() : 26;
    for (let day = 2; day <= last; day += 3 + Math.floor(rnd() * 3)) {
      baseExpenses.push({ id: expId(), date: d(day), category: 'Tea / Snacks', amount: pick([50, 60, 80, 120, 150, 200]), remarks: pick(['Cha', 'Cha & biscuit – teachers room', 'Tea for guardian meeting', 'Snacks – staff meeting', 'Cha – visitors']), channel: 'Cash', voucher: '', by: pick(['Md. Rafiq', 'Abdul Karim']) });
    }
    if (m % 2 === 0) baseExpenses.push({ id: expId(), date: d(12), category: 'Stationery', amount: 800 + Math.floor(rnd() * 25) * 100, remarks: pick(['Chalk, marker & duster', 'Printer paper & toner', 'Register khata', 'Exam answer sheets']), channel: 'Cash', voucher: '', by: 'Abdul Karim' });
    if (m === 2 || m === 7) baseExpenses.push({ id: expId(), date: d(18), category: 'Maintenance', amount: 4500 + Math.floor(rnd() * 20) * 250, remarks: pick(['Fan repair – Class 6', 'Bench repair', 'Plumbing – washroom']), channel: 'Cash', voucher: '', by: 'Selina Parvin' });
  }
  baseExpenses.push({ id: expId(), date: `${YEAR}-02-21`, category: 'Event', amount: 12000, remarks: 'Ekushey February programme', channel: 'Cash', voucher: '', by: 'Selina Parvin' });
  baseExpenses.push({ id: expId(), date: `${YEAR}-03-26`, category: 'Event', amount: 15000, remarks: 'Independence Day sports', channel: 'Cash', voucher: '', by: 'Selina Parvin' });

  const extraSalary = store.get('salary_payments', []);
  const salaryVoid = store.get('salary_void', {});              // seeded salary payments that were reversed
  const salaryPayments = baseSalary.filter(p => !salaryVoid[p.id]).concat(extraSalary);
  const extraExp = store.get('expenses', []), expMod = store.get('expenses_mod', {});
  let expCounter = Math.max(expSeq, ...extraExp.map(e => +e.id.slice(-4)));
  function expenses() {
    return baseExpenses.concat(extraExp).map(e => (e.id in expMod ? expMod[e.id] : e)).filter(Boolean)
      .sort((a, b) => b.date.localeCompare(a.date) || b.id.localeCompare(a.id));
  }
  const findExpense = id => expenses().find(e => e.id === id);
  /** Add a manual expense (e.g. "Tea / Snacks · 50 · Cha"). */
  function addExpense(o) {
    const e = Object.assign({ channel: 'Cash', voucher: '', by: currentUserName() }, o, { id: `EXP-${YEAR}-${pad(++expCounter, 4)}`, amount: Math.round(+o.amount), createdAt: nowStamp() });
    extraExp.push(e); store.set('expenses', extraExp);
    return e;
  }
  function updateExpense(id, o) {
    const cur = findExpense(id);
    if (!cur || cur.auto) return null;
    const e = Object.assign({}, cur, o, { amount: Math.round(+o.amount), editedAt: nowStamp() });
    const xi = extraExp.findIndex(x => x.id === id);
    if (xi >= 0) { extraExp[xi] = e; store.set('expenses', extraExp); } else { expMod[id] = e; store.set('expenses_mod', expMod); }
    return e;
  }
  function deleteExpense(id) {
    const cur = findExpense(id);
    if (!cur || cur.auto) return false;
    const xi = extraExp.findIndex(x => x.id === id);
    if (xi >= 0) { extraExp.splice(xi, 1); store.set('expenses', extraExp); } else { expMod[id] = null; store.set('expenses_mod', expMod); }
    return true;
  }

  /** Remove an expense from the books (manual void, or the expense of a reversed salary). */
  function dropExpense(id) {
    const xi = extraExp.findIndex(x => x.id === id);
    if (xi >= 0) { extraExp.splice(xi, 1); store.set('expenses', extraExp); } else { expMod[id] = null; store.set('expenses_mod', expMod); }
  }
  /** Void a manual expense entered by mistake (utility bill, tea, …). Logged in the void log. */
  function voidExpense(id, reason, note) {
    const e = findExpense(id);
    if (!e || e.auto) return null;
    dropExpense(id);
    S.addVoidLog({ type: 'Expense', ref: id, party: e.category, amount: e.amount, date: e.date, reason, note: note || '', by: currentUserName(), detail: e.remarks });
    return e;
  }
  const isAdmin = u => (u || currentUser()).role === 'Admin';

  /* ---------- salary payments ---------- */
  const salaryPaid = (staffId, key) => salaryPayments.find(p => p.staffId === staffId && p.month === key);
  /** Pay salary for one month. Each payment is also posted to Expenditure (category Salary). */
  function paySalary(list, meta) {
    const out = [];
    list.forEach(x => {
      const s = findStaff(x.staffId);
      if (!s || salaryPaid(s.id, meta.month)) return;
      const net = Math.round(+x.basic + (+x.bonus || 0) - (+x.deduction || 0));
      const e = addExpense({ date: meta.date, category: 'Salary', amount: net, channel: meta.channel, voucher: meta.voucher || '', remarks: `Salary ${ymLabel(meta.month)} – ${s.name} (${s.designation})${x.note ? ' · ' + x.note : ''}`, auto: true });
      const p = { id: `SAL-${meta.month}-${s.id}`, staffId: s.id, month: meta.month, basic: +x.basic, bonus: +x.bonus || 0, deduction: +x.deduction || 0, net, note: x.note || '', date: meta.date, channel: meta.channel, expenseId: e.id, by: currentUserName() };
      e.salaryId = p.id; store.set('expenses', extraExp);
      salaryPayments.push(p); extraSalary.push(p); out.push(p);
    });
    store.set('salary_payments', extraSalary);
    return out;
  }

  /** Unpay a salary paid by mistake: the payment and its Salary expense are reversed; the month shows unpaid again. */
  function unpaySalary(id, reason, note) {
    const i = salaryPayments.findIndex(p => p.id === id);
    if (i < 0) return null;
    const p = salaryPayments[i], s = findStaff(p.staffId);
    salaryPayments.splice(i, 1);
    const xi = extraSalary.findIndex(x => x.id === id);
    if (xi >= 0) { extraSalary.splice(xi, 1); store.set('salary_payments', extraSalary); } else { salaryVoid[id] = true; store.set('salary_void', salaryVoid); }
    if (p.expenseId) dropExpense(p.expenseId);
    S.addVoidLog({ type: 'Salary', ref: `${p.expenseId || id}`, party: s ? `${s.name} (${s.id})` : p.staffId, amount: p.net, date: p.date, reason, note: note || '', by: currentUserName(), detail: `Salary ${ymLabel(p.month)}` });
    return p;
  }

  /* ---------- attendance ---------- */
  const ATT = { P: 'Present', A: 'Absent', L: 'Late', V: 'Leave' };
  const weekend = d => { const x = new Date(d).getDay(); return x === 5 || x === 6; };     // Friday & Saturday
  /* holiday calendar (entered by admin) — one entry per date */
  const HOLIDAY_TYPES = ['Govt. holiday', 'Religious', 'School vacation', 'Exam break', 'Other'];
  const seedHolidays = [
    ['02-21', 'International Mother Language Day', 'Govt. holiday'], ['03-26', 'Independence Day', 'Govt. holiday'],
    ['03-19', 'Eid-ul-Fitr vacation', 'Religious'], ['03-20', 'Eid-ul-Fitr', 'Religious'], ['03-21', 'Eid-ul-Fitr vacation', 'Religious'], ['03-22', 'Eid-ul-Fitr vacation', 'Religious'],
    ['04-14', 'Pohela Boishakh', 'Govt. holiday'], ['05-01', 'May Day', 'Govt. holiday'],
    ['05-26', 'Eid-ul-Adha vacation', 'Religious'], ['05-27', 'Eid-ul-Adha', 'Religious'], ['05-28', 'Eid-ul-Adha vacation', 'Religious'],
    ['08-15', 'National Mourning Day', 'Govt. holiday'], ['10-20', 'Durga Puja (Bijoya Dashami)', 'Religious'],
    ['11-19', 'Annual sports day', 'Other'], ['12-16', 'Victory Day', 'Govt. holiday'], ['12-25', 'Christmas Day', 'Religious'],
    ['12-27', 'Winter vacation', 'School vacation'], ['12-28', 'Winter vacation', 'School vacation'], ['12-29', 'Winter vacation', 'School vacation'], ['12-30', 'Winter vacation', 'School vacation'], ['12-31', 'Winter vacation', 'School vacation']
  ].map(([md, title, type]) => ({ date: `${YEAR}-${md}`, title, type }));
  const holidays = store.get('holidays_v2', null) || seedHolidays;
  const saveHolidays = () => { holidays.sort((a, b) => a.date.localeCompare(b.date)); store.set('holidays_v2', holidays); };
  const holidayOn = d => holidays.find(x => x.date === d) || null;
  const isWeekend = weekend;
  const isOffDay = d => weekend(d) || !!holidayOn(d);
  /** Add a holiday for one date or a date range (weekends inside a range are skipped). Returns the dates added/updated. */
  function addHoliday(o) {
    const out = [], to = o.to && o.to > o.from ? o.to : o.from;
    for (let d = new Date(o.from); iso(d) <= to; d.setDate(d.getDate() + 1)) {
      const k = iso(d);
      if (to !== o.from && weekend(k)) continue;
      const cur = holidayOn(k), rec = { date: k, title: o.title, type: o.type || 'Other', by: currentUserName() };
      if (cur) Object.assign(cur, rec); else holidays.push(rec);
      out.push(k);
    }
    saveHolidays();
    return out;
  }
  function removeHoliday(d) { const i = holidays.findIndex(x => x.date === d); if (i >= 0) { holidays.splice(i, 1); saveHolidays(); } }
  const offReason = d => holidayOn(d) ? holidayOn(d).title : weekend(d) ? 'Weekend (Friday / Saturday)' : '';
  const SEED_FROM = `${YEAR}-11-01`;
  const h = str => { let x = 7; for (let i = 0; i < str.length; i++) x = (x * 31 + str.charCodeAt(i)) % 100000; return x; };
  const seedStatus = (key, d) => { const v = h(key + d) % 100; return v < 86 ? 'P' : v < 92 ? 'L' : v < 97 ? 'A' : 'V'; };
  const seeded = d => d >= SEED_FROM && d < TODAY_ISO && !isOffDay(d);

  // student attendance: one sheet per date + class + section
  const stuAtt = store.get('att_students', {});
  const sheetKey = (d, cls, sec) => `${d}|${cls}|${sec}`;
  const classRoster = (cls, sec) => S.students.filter(s => s.cls === cls && s.section === sec && S.isActive(s) && S.sessionOf(s) === YEAR).sort((a, b) => a.roll - b.roll);
  function studentSheet(d, cls, sec) {
    const k = sheetKey(d, cls, sec);
    if (stuAtt[k]) return stuAtt[k];
    if (!seeded(d)) return null;
    const marks = {};
    classRoster(cls, sec).forEach(s => { if (s.admission <= d) marks[s.id] = seedStatus(s.id, d); });
    return { marks, by: 'Class teacher', at: d + 'T09:15', seeded: true };
  }
  function saveStudentSheet(d, cls, sec, marks) {
    stuAtt[sheetKey(d, cls, sec)] = { marks, by: currentUserName(), at: nowStamp() };
    store.set('att_students', stuAtt);
  }
  // staff attendance: one sheet per date
  const stfAtt = store.get('att_staff', {});
  function staffSheet(d) {
    if (stfAtt[d]) return stfAtt[d];
    if (!seeded(d)) return null;
    const marks = {}, times = {};
    staff.filter(s => s.status === 'Active' && s.joinDate <= d).forEach(s => {
      const st = seedStatus(s.id, d); marks[s.id] = st;
      if (st === 'P') times[s.id] = `07:${pad(30 + h(s.id + d) % 25)}`;
      if (st === 'L') times[s.id] = `08:${pad(5 + h(s.id + d) % 40)}`;
    });
    return { marks, times, by: 'Selina Parvin', at: d + 'T10:00', seeded: true };
  }
  function saveStaffSheet(d, marks, times) {
    const old = stfAtt[d], self = Object.assign({}, old && old.self);
    Object.keys(self).forEach(id => { if (!old || old.marks[id] !== marks[id] || (old.times || {})[id] !== times[id]) delete self[id]; });   // a changed mark is no longer a self check-in
    stfAtt[d] = { marks, times, self, by: currentUserName(), at: nowStamp() };
    store.set('att_staff', stfAtt);
  }
  /** Mark one staff member on a date (teacher self check-in, or admin on their behalf). */
  function markStaff(d, staffId, status, time, self) {
    const cur = staffSheet(d) || { marks: {}, times: {} };
    const marks = Object.assign({}, cur.marks), times = Object.assign({}, cur.times || {}), selfMarked = Object.assign({}, cur.self || {});
    marks[staffId] = status;
    if (time) times[staffId] = time; else delete times[staffId];
    if (self) selfMarked[staffId] = nowStamp(); else delete selfMarked[staffId];
    stfAtt[d] = { marks, times, self: selfMarked, by: cur.seeded ? currentUserName() : (cur.by || currentUserName()), at: cur.seeded ? nowStamp() : (cur.at || nowStamp()) };
    store.set('att_staff', stfAtt);
    return stfAtt[d];
  }
  /** Classes of a teacher: their class-teacher class plus any extra classes the admin gave the user. */
  function teacherClasses(u) {
    u = u || currentUser();
    const s = findStaff(u.staffId), list = (u.classes || []).slice();
    if (s && s.classTeacherOf && !list.includes(s.classTeacherOf)) list.unshift(s.classTeacherOf);
    return list;
  }
  /** School days between two dates (inclusive, up to today). */
  function schoolDays(from, to) {
    const out = [], end = to > TODAY_ISO ? TODAY_ISO : to;
    for (let d = new Date(from); iso(d) <= end; d.setDate(d.getDate() + 1)) if (!isOffDay(iso(d))) out.push(iso(d));
    return out;
  }

  /* ---------- users & menu access ---------- */
  // every menu id from the admin sidebar; App renders the menu from this list
  const MENU = [
    { h: 'Main' },
    { id: 'dashboard', t: 'Dashboard', i: 'bi-grid-1x2', href: 'dashboard.html' },
    { id: 'collection', t: 'Fee Collection', i: 'bi-cash-coin', href: 'collection.html' },
    { h: 'Students' },
    { id: 'students', t: 'Student List', i: 'bi-people', href: 'students.html' },
    { id: 'student-form', t: 'Add Student', i: 'bi-person-plus', href: 'student-form.html' },
    { id: 'student-bulk', t: 'Bulk Add Students', i: 'bi-file-earmark-spreadsheet', href: 'student-bulk.html' },
    { id: 'promotion', t: 'Promotion', i: 'bi-arrow-up-circle', href: 'promotion.html' },
    { h: 'Attendance' },
    { id: 'attendance-student', t: 'Student Attendance', i: 'bi-person-check', href: 'attendance-student.html' },
    { id: 'attendance-staff', t: 'Staff Attendance', i: 'bi-clipboard-check', href: 'attendance-staff.html' },
    { id: 'holidays', t: 'Holiday Calendar', i: 'bi-calendar-event', href: 'holidays.html' },
    { h: 'Exam & Result' },
    { id: 'exam-setup', t: 'Exam Setup', i: 'bi-journal-bookmark', href: 'exam-setup.html' },
    { id: 'marks-entry', t: 'Marks Entry', i: 'bi-pencil-square', href: 'marks-entry.html' },
    { id: 'results', t: 'Results & Cards', i: 'bi-award', href: 'results.html' },
    { h: 'Staff & Accounts' },
    { id: 'staff', t: 'Staff', i: 'bi-person-badge', href: 'staff.html' },
    { id: 'salary', t: 'Salary Payment', i: 'bi-wallet', href: 'salary.html' },
    { id: 'expenses', t: 'Expenditure', i: 'bi-journal-minus', href: 'expenses.html' },
    { h: 'Fees Setup' },
    { id: 'components', t: 'Fee Components', i: 'bi-boxes', href: 'components.html' },
    { id: 'fee-config', t: 'Fee Configuration', i: 'bi-sliders', href: 'fee-config.html' },
    { id: 'payable-months', t: 'Payable Months', i: 'bi-calendar3', href: 'payable-months.html' },
    { id: 'adhoc-upload', t: 'Adhoc Fee Upload', i: 'bi-file-earmark-arrow-up', href: 'adhoc-upload.html' },
    { h: 'Reports' },
    { id: 'report-due', t: 'Due List', i: 'bi-exclamation-octagon', href: 'reports.html?r=due' },
    { id: 'report-outstanding', t: 'Total Outstanding', i: 'bi-pie-chart', href: 'reports.html?r=outstanding' },
    { id: 'report-students', t: 'Student List', i: 'bi-person-lines-fill', href: 'reports.html?r=students' },
    { id: 'report-coll-student', t: 'Collection · Student', i: 'bi-receipt', href: 'reports.html?r=coll-student' },
    { id: 'report-coll-class', t: 'Collection · Class', i: 'bi-building', href: 'reports.html?r=coll-class' },
    { id: 'report-channel', t: 'Channel Summary', i: 'bi-wallet2', href: 'reports.html?r=channel' },
    { id: 'report-waiver', t: 'Waiver Report', i: 'bi-dash-circle', href: 'reports.html?r=waiver' },
    { id: 'report-promotion', t: 'Promotion Report', i: 'bi-graph-up-arrow', href: 'reports.html?r=promotion' },
    { id: 'report-expense', t: 'Expenditure Report', i: 'bi-journal-minus', href: 'reports.html?r=expense' },
    { id: 'report-salary', t: 'Salary Report', i: 'bi-wallet', href: 'reports.html?r=salary' },
    { id: 'report-income-expense', t: 'Income vs Expense', i: 'bi-bar-chart-line', href: 'reports.html?r=income-expense' },
    { id: 'report-att-student', t: 'Student Attendance', i: 'bi-person-check', href: 'reports.html?r=att-student' },
    { id: 'report-void', t: 'Void / Reversal Log', i: 'bi-arrow-counterclockwise', href: 'reports.html?r=void' },
    { id: 'report-att-staff', t: 'Staff Attendance', i: 'bi-clipboard-check', href: 'reports.html?r=att-staff' },
    { h: 'System' },
    { id: 'users', t: 'Users & Access', i: 'bi-shield-lock', href: 'users.html' },
    { id: 'settings', t: 'Settings', i: 'bi-gear', href: 'settings.html' }
  ];
  const ALL_MENU = MENU.filter(m => m.id).map(m => m.id);
  // pages that are not in the menu inherit the permission of their parent page
  const PAGE_PARENT = { 'student-profile': 'students', receipt: 'collection', 'result-card': 'results' };
  const ROLE_TEMPLATES = {
    Admin: ALL_MENU,
    Manager: ALL_MENU.filter(id => id !== 'users' && id !== 'settings'),
    Teacher: [],
    Accountant: ['dashboard', 'collection', 'students', 'salary', 'expenses', 'report-due', 'report-outstanding', 'report-coll-student', 'report-coll-class', 'report-channel', 'report-waiver', 'report-expense', 'report-salary', 'report-income-expense'],
    Custom: []
  };
  const roles = Object.keys(ROLE_TEMPLATES);
  const baseUsers = [
    { username: 'admin', password: '123456', name: 'Admin User', role: 'Admin', staffId: '', menus: ALL_MENU, classes: [], active: true },
    { username: 'selina', password: '123456', name: 'Selina Parvin', role: 'Manager', staffId: 'EMP-010', menus: ROLE_TEMPLATES.Manager, classes: [], active: true },
    { username: 'karim', password: '123456', name: 'Abdul Karim', role: 'Accountant', staffId: 'EMP-009', menus: ROLE_TEMPLATES.Accountant, classes: [], active: true },
    { username: 'rahima', password: '123456', name: 'Rahima Akter', role: 'Teacher', staffId: 'EMP-001', menus: ROLE_TEMPLATES.Teacher, classes: ['Class 5|B'], active: true },
    { username: 'kamrul', password: '123456', name: 'Kamrul Hasan', role: 'Teacher', staffId: 'EMP-002', menus: [], classes: [], active: true }
  ];
  const users = store.get('users', null) || baseUsers;
  users.forEach(u => { u.menus = (u.role === 'Admin' ? ALL_MENU : u.menus || []).filter(id => ALL_MENU.includes(id)); });
  const findUser = un => users.find(u => u.username.toLowerCase() === String(un || '').toLowerCase());
  const saveUsers = () => store.set('users', users);
  function saveUser(u, oldName) {
    const i = users.findIndex(x => x.username === (oldName || u.username));
    if (i >= 0) users[i] = u; else users.push(u);
    saveUsers();
    return u;
  }
  function deleteUser(un) { const i = users.findIndex(x => x.username === un); if (i >= 0) { users.splice(i, 1); saveUsers(); } }
  /** Signed-in user (no sign-in yet → admin, so pages opened directly still work in the demo). */
  const currentUser = () => findUser(localStorage.getItem('sms_user')) || findUser('admin') || users[0];
  function currentUserName() { const u = currentUser(); return u ? u.name : 'Admin User'; }
  function login(un, pw) {
    const u = findUser(un);
    if (!u || u.password !== pw) return { error: 'Wrong username or password' };
    if (!u.active) return { error: 'This user is disabled. Contact the admin.' };
    if (u.role === 'Teacher') { localStorage.setItem('sms_user', u.username); return { user: u, portal: 'teacher', url: 'teacher/dashboard.html' }; }
    if (!u.menus.length) return { error: 'No menu has been given to this user yet.' };
    localStorage.setItem('sms_user', u.username);
    const home = u.menus.includes('dashboard') ? 'dashboard' : u.menus[0];
    return { user: u, home, url: 'admin/' + MENU.find(m => m.id === home).href };
  }
  const logout = () => localStorage.removeItem('sms_user');
  const can = (pageId, u) => { u = u || currentUser(); const id = PAGE_PARENT[pageId] || pageId; return !ALL_MENU.includes(id) || u.role === 'Admin' || u.menus.includes(id); };
  const menuItem = id => MENU.find(m => m.id === id);
  /** Classes a user may take attendance for ("Class 5|A"); empty list = every class. */
  const userClasses = u => { u = u || currentUser(); return u.role === 'Teacher' ? teacherClasses(u) : (u.classes || []); };

  Object.assign(S, {
    TODAY_ISO, iso, ymKey, ymLabel, monthEnd,
    designations, saveDesignations, subjects, staff, findStaff, saveStaff, nextStaffId, salaryOn, salaryForMonth, currentSalary,
    expenseCats, saveExpenseCats, expChannels, expenses, findExpense, addExpense, updateExpense, deleteExpense,
    salaryPayments, salaryPaid, paySalary, unpaySalary, voidExpense, isAdmin, VOID_REASONS: ['Entered by mistake', 'Wrong student / staff', 'Wrong amount', 'Duplicate entry', 'Payment failed / bounced', 'Other'],
    ATT, isOffDay, isWeekend, holidays, HOLIDAY_TYPES, holidayOn, addHoliday, removeHoliday, offReason, markStaff, teacherClasses, schoolDays, classRoster, studentSheet, saveStudentSheet, staffSheet, saveStaffSheet,
    MENU, ALL_MENU, ROLE_TEMPLATES, roles, users, findUser, saveUser, deleteUser, currentUser, currentUserName, login, logout, can, menuItem, userClasses
  });
})(window);
