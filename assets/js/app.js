/* =========================================================================
   SMS – Shared UI helpers + layout (sidebar, topbar, student navbar)
   Pages declare:  <body data-role="admin|student" data-page="id"
                         data-title="Page title" data-crumb="Section">
   ========================================================================= */
(function ($, w) {
  'use strict';
  const S = w.SMS;
  const App = w.App = {};
  const body = document.body;

  /* ---------- school logo ---------- */
  const appSrc = (document.querySelector('script[src$="assets/js/app.js"]') || { getAttribute: () => 'assets/js/app.js' }).getAttribute('src');
  App.BASE = appSrc.replace('assets/js/app.js', '');                       // '' on root pages, '../' inside admin/ student/ teacher/
  App.absUrl = u => new URL(u, location.href).href;
  /** Logo URL: an uploaded logo (Settings) or the bundled one; big = print quality. */
  App.logoUrl = big => S.school.logo || App.BASE + 'assets/img/logo-' + (big ? 512 : 160) + '.webp';
  App.logo = (size = 40, cls = '') => `<img src="${App.logoUrl(size > 90)}" alt="${String(S.school.name).replace(/"/g, '')} logo" class="school-logo ${cls}" width="${size}" height="${size}">`;
  (function () { const l = document.createElement('link'); l.rel = 'icon'; l.href = App.logoUrl(false); document.head.appendChild(l); })();

  /* ---------- formatting ---------- */
  App.money = n => '৳ ' + Math.round(Number(n) || 0).toLocaleString('en-IN');
  App.num = n => Math.round(Number(n) || 0).toLocaleString('en-IN');
  App.esc = s => String(s === undefined || s === null ? '' : s).replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  App.qs = k => new URLSearchParams(location.search).get(k);
  App.date = d => d ? new Date(d).toLocaleDateString('en-GB', { day: '2-digit', month: 'short', year: 'numeric' }) : '';
  App.dateTime = d => d ? new Date(d).toLocaleString('en-GB', { day: '2-digit', month: 'short', year: 'numeric', hour: '2-digit', minute: '2-digit' }) : '';
  App.pct = (a, b) => b ? Math.round(a / b * 100) : 0;

  App.badge = (text, tone) => `<span class="badge bs-${tone}">${App.esc(text)}</span>`;
  App.statusBadge = st => {
    const map = { Paid: 'success', Clear: 'success', Eligible: 'success', Active: 'success', Promoted: 'teal', Partial: 'warning', Due: 'danger', Overdue: 'danger', Blocked: 'danger', Waived: 'secondary', Upcoming: 'info', Inactive: 'secondary', Override: 'violet', Void: 'danger', Voided: 'danger', Reversed: 'danger' };
    return App.badge(st, map[st] || 'secondary');
  };
  const typeMeta = {
    onetime: { label: 'One-time', tone: 'primary', icon: 'bi-1-circle', cls: 'ic-blue' },
    monthly: { label: 'Monthly', tone: 'teal', icon: 'bi-calendar-month', cls: 'ic-teal' },
    periodic: { label: 'Periodic', tone: 'violet', icon: 'bi-calendar-range', cls: 'ic-violet' },
    adhoc: { label: 'Adhoc', tone: 'warning', icon: 'bi-lightning-charge', cls: 'ic-amber' }
  };
  App.typeMeta = typeMeta;
  App.typeBadge = t => App.badge((typeMeta[t] || {}).label || t, (typeMeta[t] || {}).tone || 'secondary');
  /** Fee rule source badge (Student / Class + Category / Category / Class Default). */
  App.sourceBadge = src => App.badge(src, { Student: 'violet', 'Class + Category': 'info', Category: 'primary', 'Class Default': 'teal', 'Not set': 'danger' }[src] || 'secondary');
  /** Text for resolveFeeAll(): "৳1,200" or month-wise "Jan ৳500 · Jun ৳300 · Nov ৳1,000". */
  App.feeText = list => list.length === 1 && list[0].month === null ? App.money(list[0].amount)
    : list.map(x => `<span class="text-nowrap">${S.mShort[x.month]} ${App.money(x.amount)}</span>`).join(' · ');
  App.channel = id => S.channels.find(c => c.id === id) || (id === 'Waiver' ? { id, icon: 'bi-dash-circle', color: '#0D9488' } : { id, icon: 'bi-wallet2', color: '#64748B' });
  App.channelBadge = id => { const c = App.channel(id); return `<span class="d-inline-flex align-items-center gap-1 fw-semi" style="color:${c.color}"><i class="bi ${c.icon}"></i>${App.esc(id)}</span>`; };

  const palette = ['#1E3A8A', '#0D9488', '#7C3AED', '#DB2777', '#EA580C', '#0284C7', '#16A34A', '#9333EA', '#B45309'];
  App.initials = n => String(n || '?').split(' ').filter(Boolean).slice(0, 2).map(x => x[0]).join('').toUpperCase();
  App.avatar = (name, size = 36, photo) => {
    if (photo) return `<img src="${photo}" class="avatar" style="width:${size}px;height:${size}px" alt="">`;
    let h = 0; String(name).split('').forEach(c => { h = (h * 31 + c.charCodeAt(0)) >>> 0; });
    return `<span class="avatar" style="width:${size}px;height:${size}px;background:${palette[h % palette.length]};font-size:${Math.round(size * 0.38)}px">${App.initials(name)}</span>`;
  };
  App.person = (s, sub) => `<div class="person">${App.avatar(s.name, 34, s.photo)}<div><div class="nm">${App.esc(s.name)}</div><div class="sub">${sub !== undefined ? sub : App.esc(s.id)}</div></div></div>`;
  App.classLabel = s => `${App.esc(s.cls)}${s.section ? ' – ' + App.esc(s.section) : ''}`;

  /* ---------- amount in words (Bangladeshi system) ---------- */
  const ones = ['', 'One', 'Two', 'Three', 'Four', 'Five', 'Six', 'Seven', 'Eight', 'Nine', 'Ten', 'Eleven', 'Twelve', 'Thirteen', 'Fourteen', 'Fifteen', 'Sixteen', 'Seventeen', 'Eighteen', 'Nineteen'];
  const tens = ['', '', 'Twenty', 'Thirty', 'Forty', 'Fifty', 'Sixty', 'Seventy', 'Eighty', 'Ninety'];
  const two = n => n < 20 ? ones[n] : tens[Math.floor(n / 10)] + (n % 10 ? ' ' + ones[n % 10] : '');
  const three = n => (n >= 100 ? ones[Math.floor(n / 100)] + ' Hundred' + (n % 100 ? ' ' : '') : '') + (n % 100 ? two(n % 100) : '');
  App.words = n => {
    n = Math.round(Math.abs(n || 0));
    if (!n) return 'Zero Taka Only';
    const cr = Math.floor(n / 1e7); n %= 1e7;
    const lk = Math.floor(n / 1e5); n %= 1e5;
    const th = Math.floor(n / 1e3); n %= 1e3;
    return [cr && three(cr) + ' Crore', lk && two(lk) + ' Lakh', th && two(th) + ' Thousand', n && three(n)].filter(Boolean).join(' ') + ' Taka Only';
  };

  /* ---------- feedback ---------- */
  App.toast = (title, icon = 'success') => Swal.fire({ toast: true, position: 'top-end', icon, title, showConfirmButton: false, timer: 2200, timerProgressBar: true });
  App.confirm = (title, html, confirmButtonText = 'Yes, continue', icon = 'question') =>
    Swal.fire({ title, html, icon, showCancelButton: true, confirmButtonText, confirmButtonColor: '#1E3A8A', cancelButtonColor: '#94A3B8', reverseButtons: true }).then(r => r.isConfirmed);

  /* ---------- tables ---------- */
  App.dt = (sel, opts) => $(sel).DataTable($.extend(true, {
    pageLength: 10,
    lengthMenu: [10, 25, 50, 100],
    language: { search: '', searchPlaceholder: 'Search…', emptyTable: 'No records found', zeroRecords: 'No matching records' },
    autoWidth: false
  }, opts || {}));

  const strip = h => $('<div>').html(h).text().replace(/\s+/g, ' ').trim();
  App.exportAOA = (aoa, file, sheet) => {
    const ws = XLSX.utils.aoa_to_sheet(aoa);
    ws['!cols'] = (aoa[0] || []).map((_, i) => ({ wch: Math.min(40, Math.max(10, ...aoa.map(r => String(r[i] === undefined ? '' : r[i]).length + 2))) }));
    const wb = XLSX.utils.book_new();
    XLSX.utils.book_append_sheet(wb, ws, (sheet || 'Sheet1').slice(0, 30));
    XLSX.writeFile(wb, file);
  };
  /** Export all filtered rows of a DataTable (skips columns with class "no-export"). */
  App.exportDT = (dt, file, title) => {
    const cols = [];
    dt.columns().every(function (i) { if (!$(this.header()).hasClass('no-export')) cols.push(i); });
    const aoa = [];
    if (title) aoa.push([title], []);
    aoa.push(cols.map(i => strip($(dt.column(i).header()).html())));
    dt.rows({ search: 'applied', order: 'applied' }).every(function () {
      const ri = this.index();
      aoa.push(cols.map(i => {
        const t = strip(String(dt.cell(ri, i).render('display')));
        const n = t.replace(/[৳,\s]/g, '');
        return /^-?\d+(\.\d+)?$/.test(n) && /৳/.test(t) ? +n : t;
      }));
    });
    App.exportAOA(aoa, file, title);
    App.toast('Excel exported');
  };

  App.options = (list, opts = {}) => (opts.all ? `<option value="">${App.esc(opts.all)}</option>` : '') +
    list.map(x => typeof x === 'object' ? `<option value="${App.esc(x.value)}">${App.esc(x.text)}</option>` : `<option>${App.esc(x)}</option>`).join('');
  App.monthOptions = (opts = {}) => App.options(S.months.map((m, i) => ({ value: i, text: `${m} ${S.YEAR}` })), opts);

  /** Bootstrap toggle-button month grid. name = input name, checked = [monthIdx] */
  App.monthGrid = (name, checked = [], opts = {}) => `<div class="month-grid ${opts.cols4 ? 'cols-4' : ''}">` +
    S.mShort.map((m, i) => `<input type="checkbox" class="btn-check" id="${name}-${i}" name="${name}" value="${i}" ${checked.includes(i) ? 'checked' : ''} ${opts.disabled ? 'disabled' : ''} autocomplete="off"><label class="btn" for="${name}-${i}">${m}</label>`).join('') + '</div>';
  App.checkedMonths = name => $(`input[name="${name}"]:checked`).map((_, e) => +e.value).get();
  App.monthList = arr => (arr && arr.length === 12) ? 'All 12 months' : (arr || []).map(m => S.mShort[m]).join(', ') || '—';

  /** Select2 student picker. */
  App.studentPicker = ($el, opts = {}) => {
    const list = opts.filter ? S.students.filter(opts.filter) : S.students;
    $el.select2({
      theme: 'bootstrap-5', width: '100%', placeholder: opts.placeholder || 'Search by ID, name or phone…', allowClear: true,
      dropdownParent: opts.parent,
      data: list.map(s => ({ id: s.id, text: `${s.id} – ${s.name} (${s.cls}-${s.section})`, s })),
      matcher: (p, d) => {
        if (!p.term || !d.s) return d;
        const t = p.term.toLowerCase();
        return (d.s.id + ' ' + d.s.name + ' ' + d.s.phone).toLowerCase().includes(t) ? d : null;
      },
      templateResult: d => d.s ? $(`<div class="person">${App.avatar(d.s.name, 28)}<div><div class="nm" style="font-size:.85rem">${App.esc(d.s.name)}</div><div class="sub">${d.s.id} · ${App.esc(d.s.cls)}-${d.s.section} · ${d.s.phone}${d.s.status === 'Inactive' ? ' · <span class="text-danger">Inactive</span>' : ''}</div></div></div>`) : d.text
    });
    if (!opts.keep) $el.val(null).trigger('change');
  };

  /** "Void" badge with the reason as a tooltip (for voided receipts). */
  App.voidBadge = info => `<span class="badge bs-danger" title="${App.esc((info.reason || '') + (info.note ? ' – ' + info.note : '') + ' · by ' + (info.by || '') + ' · ' + App.dateTime(info.at))}"><i class="bi bi-x-octagon me-1"></i>Void</span>`;
  /** Ask for a void reason (admin). Resolves { reason, note } or null. */
  App.voidDialog = (title, html, btn) => Swal.fire({
    title, icon: 'warning', showCancelButton: true, confirmButtonText: btn || 'Void', confirmButtonColor: '#DC2626', focusCancel: true,
    html: `<div class="text-start small">${html}<label class="form-label mt-3">Reason <span class="text-danger">*</span></label><select id="vdReason" class="form-select mb-2">${S.VOID_REASONS.map(r => `<option>${r}</option>`).join('')}</select>
      <label class="form-label">Note</label><input id="vdNote" class="form-control" placeholder="What happened?"><div class="text-muted mt-2"><i class="bi bi-shield-lock me-1"></i>Recorded in the Void / Reversal Log with your name.</div></div>`,
    preConfirm: () => { const reason = $('#vdReason').val(), note = $('#vdNote').val().trim(); if (reason === 'Other' && !note) { Swal.showValidationMessage('Write a note for "Other"'); return false; } return { reason, note }; }
  }).then(r => r.isConfirmed ? r.value : null);
  /** Void a fee receipt after asking for the reason. Resolves the voided receipt or null. */
  App.voidReceipt = no => {
    const r = S.findReceipt(no), s = r && S.findStudent(r.sid);
    if (!r || S.receiptVoid(no)) return Promise.resolve(null);
    if (!S.isAdmin()) { App.toast('Only an Admin can void a payment', 'error'); return Promise.resolve(null); }
    return App.voidDialog('Void receipt ' + no + '?', `<div class="alert alert-danger py-2 mb-0"><b>${App.esc(s ? s.name : r.sid)}</b> · ${App.money(r.total)}${r.waiver ? ' + waiver ' + App.money(r.waiver) : ''}<br>${r.items.map(i => App.esc(i.name + ' ' + i.period)).join(', ')}<br><small>These fees become <b>due again</b>. The receipt stays on record marked VOID.</small></div>`, 'Void receipt')
      .then(v => { if (!v) return null; const x = S.voidReceipt(no, v.reason, v.note, S.currentUserName()); App.toast('Receipt ' + no + ' voided'); return x; });
  };

  /** Payslip HTML for a salary payment. */
  App.payslip = (p, s) => `<div class="d-flex align-items-center gap-3 mb-3 pb-2 border-bottom"><img src="${App.absUrl(App.logoUrl(true))}" alt="logo" width="64" height="64" style="border-radius:50%;object-fit:contain">
      <div class="flex-grow-1"><h5 class="mb-0">${App.esc(S.school.name)}</h5><div class="small text-muted">${App.esc(S.school.address)}</div></div>
      <div class="text-end"><div class="badge text-bg-primary">PAYSLIP</div><div class="small text-muted">${S.ymLabel(p.month)}</div></div></div>
    <table class="table table-sm small"><tr><th>Staff</th><td>${App.esc(s.name)} (${s.id})</td></tr><tr><th>Designation</th><td>${App.esc(s.designation)}${s.subject ? ' · ' + App.esc(s.subject) : ''}</td></tr>
    <tr><th>Basic salary</th><td class="text-end">${App.money(p.basic)}</td></tr><tr><th>Bonus</th><td class="text-end">${App.money(p.bonus)}</td></tr><tr><th>Deduction</th><td class="text-end">− ${App.money(p.deduction)}</td></tr>
    <tr class="table-light"><th>Net paid</th><td class="text-end fw-bold">${App.money(p.net)}</td></tr>
    <tr><th>Paid on</th><td>${App.date(p.date)} · ${App.esc(p.channel)}</td></tr><tr><th>Expense entry</th><td>${App.esc(p.expenseId)}</td></tr>${p.note ? `<tr><th>Note</th><td>${App.esc(p.note)}</td></tr>` : ''}<tr><th>Paid by</th><td>${App.esc(p.by)}</td></tr></table>
    <div class="d-flex justify-content-between small text-muted mt-4"><span>Received by ______________</span><span>Authorised by ______________</span></div>`;
  /** Print a piece of HTML in a clean window (payslips, slips). */
  App.printHtml = (html, title) => {
    const w = window.open('', '_blank');
    if (!w) return App.toast('Allow pop-ups to print', 'warning');
    w.document.write('<html><head><title>' + App.esc(title || 'Print') + '</title><link href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css" rel="stylesheet"></head><body class="p-4" style="max-width:640px;margin:auto">' + html + '<scr' + 'ipt>setTimeout(function(){print()},500)</scr' + 'ipt></body></html>');
    w.document.close();
  };
  /** Month calendar. cell(iso) → { cls, html, title } for each day. Week starts Saturday (Bangladesh school week). */
  /* ---------- result card (admin Result Card page + student My Results) ---------- */
  (function () {
    const gTone = g => g === 'F' ? '#DC2626' : g === 'A+' ? '#15803D' : '#1E3A8A';
    const remark = (r) => r.status === 'Incomplete' ? 'Result pending' : r.status === 'Failed' ? 'Needs improvement – must work harder' : r.gpa >= 5 ? 'Outstanding' : r.gpa >= 4 ? 'Excellent' : r.gpa >= 3.5 ? 'Very good' : r.gpa >= 3 ? 'Good' : r.gpa >= 2 ? 'Satisfactory' : 'Fair';
    const head = (title, sub) => `<div class="rc-head"><img src="${App.absUrl(App.logoUrl(true))}" alt="logo" class="rc-logo">
        <div class="text-center flex-grow-1"><div class="rc-school">${App.esc(S.school.name)}</div><div class="small">${App.esc(S.school.address)} · EIIN ${App.esc(S.school.eiin || '')}</div>
        <div class="rc-title">${title}</div><div class="fw-semi">${sub}</div></div><div class="rc-logo"></div></div>`;
    const stuInfo = (s, extra) => `<table class="rc-info"><tr><th>Student name</th><td colspan="3"><b>${App.esc(s.name)}</b></td><th>Student ID</th><td>${s.id}</td></tr>
        <tr><th>Class</th><td>${App.esc(s.cls)}</td><th>Section</th><td>${s.section}</td><th>Roll</th><td>${s.roll}</td></tr>
        <tr><th>Guardian</th><td colspan="3">${App.esc(s.guardian || '')}${s.relation ? ' (' + App.esc(s.relation) + ')' : ''}</td><th>Session</th><td>${S.sessionOf(s)}</td></tr>${extra || ''}</table>`;
    const scale = () => `<table class="rc-scale"><tr><th>Marks %</th>${S.GRADES.map((g, i) => `<td>${i ? g[0] + '–' + (S.GRADES[i - 1][0] - 1) : g[0] + '–100'}</td>`).join('')}</tr>
        <tr><th>Grade</th>${S.GRADES.map(g => `<td>${g[1]}</td>`).join('')}</tr><tr><th>Point</th>${S.GRADES.map(g => `<td>${g[2]}</td>`).join('')}</tr></table>`;
    const signs = () => `<div class="rc-sign"><div>Class Teacher</div><div>Guardian</div><div>Head Teacher</div></div>`;

    function termCard(tid, r) {
      const t = S.findTerm(tid), s = r.s, ct = S.staff.find(x => x.classTeacherOf === `${s.cls}|${s.section}`);
      return `<div class="result-card">${head('Result Card', `${App.esc(t.name)} · ${S.YEAR}`)}
        ${stuInfo(s, ct ? `<tr><th>Class teacher</th><td colspan="5">${App.esc(ct.name)}</td></tr>` : '')}
        <table class="rc-marks"><thead><tr><th style="width:36px">#</th><th class="text-start">Subject</th><th>Full marks</th><th>Pass marks</th><th>Obtained</th><th>Letter grade</th><th>Grade point</th></tr></thead>
        <tbody>${r.lines.map((l, i) => `<tr><td>${i + 1}</td><td class="text-start">${App.esc(l.name)}</td><td>${l.full}</td><td>${l.pass}</td>
          <td class="fw-bold" style="${l.grade === 'F' ? 'color:#DC2626' : ''}">${l.obtained === null ? '—' : l.obtained === 'AB' ? 'Absent' : l.obtained}</td><td class="fw-bold" style="color:${gTone(l.grade)}">${l.grade || '—'}</td><td>${l.gp === null ? '—' : l.gp.toFixed(2)}</td></tr>`).join('')}</tbody>
        <tfoot><tr><th colspan="2" class="text-start">Total</th><th>${r.full}</th><th></th><th>${App.num(r.total)}</th><th colspan="2">${r.pct.toFixed(2)}%</th></tr></tfoot></table>
        <div class="rc-sum">
          <div><span>GPA</span><b>${r.gpa === null ? '—' : r.gpa.toFixed(2)}</b></div>
          <div><span>Letter grade</span><b style="color:${gTone(r.grade)}">${r.grade || '—'}</b></div>
          <div><span>Result</span><b style="color:${r.status === 'Passed' ? '#15803D' : r.status === 'Failed' ? '#DC2626' : '#B45309'}">${r.status === 'Incomplete' ? 'Pending' : r.status}</b></div>
          <div><span>Position (class)</span><b>${r.classPos || '—'}</b></div>
          <div><span>Position (section)</span><b>${r.secPos || '—'}</b></div>
        </div>
        <div class="rc-remark"><b>Remarks:</b> ${remark(r)}${r.fails ? ` · Failed in ${r.fails} subject${r.fails > 1 ? 's' : ''}` : ''}</div>
        ${scale()}${signs()}<div class="rc-foot">Generated ${App.date(S.TODAY_ISO)} · ${App.esc(S.school.name)} · Result Management System</div></div>`;
    }
    function allTermsCard(s, only) {
      const ts = S.termsOf(s.cls).filter(t => !only || only(t)), res = ts.map(t => ({ t, r: S.classResults(t.id, s.cls).find(x => x.s.id === s.id) })).filter(x => x.r);
      const subs = S.examSubjects(s.cls);
      return `<div class="result-card">${head('Progress Report', `All exams · ${S.YEAR}`)}${stuInfo(s)}
        <table class="rc-marks"><thead><tr><th class="text-start" rowspan="2">Subject</th>${res.map(x => `<th colspan="2">${App.esc(x.t.name)}</th>`).join('')}</tr>
          <tr>${res.map(() => '<th>Marks</th><th>Grade</th>').join('')}</tr></thead>
        <tbody>${subs.map(sub => `<tr><td class="text-start">${App.esc(sub.name)}</td>${res.map(x => { const l = x.r.lines.find(y => y.code === sub.code); return l ? `<td class="fw-semi">${l.obtained === null ? '—' : l.obtained === 'AB' ? 'AB' : l.obtained}<span class="text-muted small">/${l.full}</span></td><td class="fw-bold" style="color:${gTone(l.grade)}">${l.grade || '—'}</td>` : '<td>—</td><td>—</td>'; }).join('')}</tr>`).join('')}</tbody>
        <tfoot><tr><th class="text-start">Total</th>${res.map(x => `<th colspan="2">${App.num(x.r.total)} / ${x.r.full}</th>`).join('')}</tr>
          <tr><th class="text-start">GPA · Grade</th>${res.map(x => `<th colspan="2">${x.r.gpa === null ? 'Pending' : x.r.gpa.toFixed(2) + ' · ' + x.r.grade}</th>`).join('')}</tr>
          <tr><th class="text-start">Position (class / section)</th>${res.map(x => `<th colspan="2">${x.r.classPos || '—'} / ${x.r.secPos || '—'}</th>`).join('')}</tr></tfoot></table>
        ${scale()}${signs()}<div class="rc-foot">Generated ${App.date(S.TODAY_ISO)} · ${App.esc(S.school.name)} · Result Management System</div></div>`;
    }

    /** One term's result card. r = an entry of S.classResults(). */
    App.resultCard = termCard;
    /** Progress report across terms; only(term) filters the terms (e.g. published only). */
    App.progressCard = allTermsCard;
    App.resultRemark = remark;
  })();

  App.calendar = (y, m, cell) => {
    const first = new Date(y, m, 1), days = new Date(y, m + 1, 0).getDate();
    const order = [6, 0, 1, 2, 3, 4, 5], names = ['Sat', 'Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri'];
    const lead = order.indexOf(first.getDay());
    let html = `<div class="cal"><div class="cal-head">${names.map((n, i) => `<div class="${i === 0 || i === 6 ? 'we' : ''}">${n}</div>`).join('')}</div><div class="cal-grid">`;
    for (let i = 0; i < lead; i++) html += '<div class="cal-cell empty"></div>';
    for (let d = 1; d <= days; d++) {
      const k = `${y}-${S.pad(m + 1)}-${S.pad(d)}`, c = cell ? cell(k) || {} : {};
      html += `<div class="cal-cell ${c.cls || ''} ${k === S.TODAY_ISO ? 'today' : ''}" data-date="${k}" title="${App.esc(c.title || '')}"><div class="cal-d">${d}</div>${c.html || ''}</div>`;
    }
    return html + '</div></div>';
  };

  /* ---------- layout: admin ---------- */
  /* menu items come from SMS.MENU (hr.js); each user only sees the menus the admin gave them */
  const visibleMenu = u => {
    const items = S.MENU.filter(m => m.h || S.can(m.id, u));
    return items.filter((m, i) => !m.h || (items[i + 1] && !items[i + 1].h));      // drop empty section headers
  };
  App.homeOf = u => { const id = S.can('dashboard', u) ? 'dashboard' : (u.menus || []).find(x => S.menuItem(x)); const m = id && S.menuItem(id); return m ? m.href : '../index.html'; };

  function renderAdmin() {
    const page = body.dataset.page, me = S.currentUser();
    const nav = visibleMenu(me).map(m => m.h ? `<div class="sb-head">${m.h}</div>` :
      `<a class="sb-link ${m.id === page ? 'active' : ''}" href="${m.href}" title="${m.t}"><i class="bi ${m.i}"></i><span>${m.t}</span></a>`).join('');
    $('body').prepend(`
      <aside class="sidebar" aria-label="Main navigation">
        <div class="sb-brand"><div class="sb-logo">${App.logo(40)}</div><div class="sb-text"><strong>${App.esc(S.school.name)}</strong><small>School Management</small></div></div>
        <nav class="sb-nav">${nav}</nav>
        <div class="sb-foot sb-text"><i class="bi bi-calendar-check me-1"></i>Academic Year ${S.YEAR}</div>
      </aside><div class="sb-backdrop"></div>`);

    const dueCount = S.students.filter(s => S.ledger(s.id).due > 0).length;
    $('.main').prepend(`
      <header class="topbar">
        <button class="btn btn-light btn-icon" id="sbToggle" aria-label="Toggle sidebar"><i class="bi bi-list fs-5"></i></button>
        <div class="tb-title">
          <h1>${App.esc(body.dataset.title || '')}</h1>
          <div class="crumb"><a href="dashboard.html">Home</a>${body.dataset.crumb ? ' / ' + App.esc(body.dataset.crumb) : ''} / ${App.esc(body.dataset.title || '')}</div>
        </div>
        <div class="ms-auto d-flex align-items-center gap-2">
          <div class="tb-search d-none d-lg-block"><i class="bi bi-search"></i><input class="form-control form-control-sm" id="tbSearch" placeholder="Student ID → collect fee" aria-label="Quick student search"></div>
          <select class="form-select form-select-sm w-auto d-none d-md-block" aria-label="Academic year"><option>${S.YEAR}</option><option>${S.YEAR - 1}</option></select>
          <div class="dropdown tb-notify">
            <button class="btn btn-light btn-icon" data-bs-toggle="dropdown" aria-label="Notifications"><i class="bi bi-bell"></i><span class="dot"></span></button>
            <div class="dropdown-menu dropdown-menu-end p-0" style="width:300px">
              <div class="px-3 py-2 border-bottom fw-semi">Notifications</div>
              <a class="dropdown-item py-2 d-flex gap-2" href="reports.html?r=due"><i class="bi bi-exclamation-circle text-danger"></i><div><div>${dueCount} students have pending dues</div><small class="text-muted">Due list report</small></div></a>
              <a class="dropdown-item py-2 d-flex gap-2" href="adhoc-upload.html"><i class="bi bi-file-earmark-excel text-success"></i><div><div>Last adhoc upload: ${App.esc(S.adhocBatches[S.adhocBatches.length - 1].batch)}</div><small class="text-muted">${App.date(S.adhocBatches[S.adhocBatches.length - 1].date)}</small></div></a>
              <a class="dropdown-item py-2 d-flex gap-2" href="promotion.html"><i class="bi bi-arrow-up-circle text-primary"></i><div><div>Promotion window open</div><small class="text-muted">Session ${S.YEAR} → ${S.YEAR + 1}</small></div></a>
            </div>
          </div>
          <div class="dropdown">
            <a href="#" class="tb-user" data-bs-toggle="dropdown">${App.avatar(me.name, 34)}<div class="d-none d-md-block lh-sm"><div class="fw-semi">${App.esc(me.name)}</div><small class="text-muted">${me.role === 'Admin' ? 'Super Admin' : App.esc(me.role)} · ${App.esc(me.username)}</small></div><i class="bi bi-chevron-down small text-muted"></i></a>
            <ul class="dropdown-menu dropdown-menu-end">
              <li class="px-3 py-1 small text-muted">${me.menus.length} menu${me.menus.length === 1 ? '' : 's'} allowed</li>
              ${S.can('settings', me) ? '<li><a class="dropdown-item" href="settings.html"><i class="bi bi-gear me-2"></i>Settings</a></li>' : ''}
              ${S.can('users', me) ? '<li><a class="dropdown-item" href="users.html"><i class="bi bi-shield-lock me-2"></i>Users &amp; Access</a></li>' : ''}
              ${me.role === 'Admin' ? '<li><a class="dropdown-item" href="#" id="resetDemo"><i class="bi bi-arrow-counterclockwise me-2"></i>Reset demo data</a></li>' : ''}
              <li><hr class="dropdown-divider"></li>
              <li><a class="dropdown-item text-danger js-logout" href="../index.html"><i class="bi bi-box-arrow-right me-2"></i>Logout</a></li>
            </ul>
          </div>
        </div>
      </header>`);
    $('.main').append(`<footer class="app-footer d-flex justify-content-between no-print"><span>© ${S.YEAR} ${App.esc(S.school.name)}</span><span>School Management System v1.0</span></footer>`);

    if (!S.can('collection', me)) $('.tb-search, .tb-notify').remove();
    $('.crumb a').first().attr('href', App.homeOf(me));
    // page guard: a user without this menu sees an access-denied card instead of the page
    if (!S.can(page, me)) {
      $('.content').html(`<div class="card mx-auto mt-4" style="max-width:520px"><div class="card-body text-center p-5">
        <div class="kpi-icon ic-red mx-auto mb-3" style="width:64px;height:64px;font-size:1.8rem"><i class="bi bi-shield-lock"></i></div>
        <h4>Access denied</h4><p class="text-muted">${App.esc(me.name)} (${App.esc(me.role)}) does not have access to this page. Ask the admin to add it from <b>Users &amp; Access</b>.</p>
        <a class="btn btn-primary" href="${App.homeOf(me)}"><i class="bi bi-house me-1"></i>Go to my home</a></div></div>`);
      App.denied = true;
      $.holdReady(true);            // keep the page script from running on the removed content
    }
    $(document).on('click', '.js-logout', () => S.logout());
    if (localStorage.getItem('sms_ui_collapsed') === '1') body.classList.add('sb-collapsed');
    $('#sbToggle').on('click', () => {
      if (window.innerWidth < 992) body.classList.toggle('sb-open');
      else { body.classList.toggle('sb-collapsed'); localStorage.setItem('sms_ui_collapsed', body.classList.contains('sb-collapsed') ? '1' : '0'); }
    });
    $('.sb-backdrop').on('click', () => body.classList.remove('sb-open'));
    $('#tbSearch').on('keydown', function (e) {
      if (e.key !== 'Enter') return;
      const v = this.value.trim();
      if (S.findStudent(v)) location.href = 'collection.html?id=' + encodeURIComponent(v);
      else App.toast('No student with ID ' + v, 'error');
    });
  }

  /* ---------- layout: student ---------- */
  App.currentStudent = () => S.findStudent(localStorage.getItem('sms_student_id')) || S.findStudent('20260904') || S.students[0];

  function renderStudent() {
    const page = body.dataset.page;
    const s = App.currentStudent();
    const links = [
      { id: 'dashboard', t: 'Dashboard', i: 'bi-house', href: 'dashboard.html' },
      { id: 'fees', t: 'My Fees', i: 'bi-journal-text', href: 'fees.html' },
      { id: 'payments', t: 'Payment History', i: 'bi-clock-history', href: 'payments.html' },
      { id: 'results', t: 'My Results', i: 'bi-award', href: 'results.html' },
      { id: 'profile', t: 'Profile', i: 'bi-person', href: 'profile.html' }
    ];
    $('body').prepend(`
      <nav class="navbar navbar-expand-lg stu-nav">
        <div class="container-xl">
          <a class="navbar-brand" href="dashboard.html">${App.logo(36)}<span>Student Portal</span></a>
          <button class="navbar-toggler" data-bs-toggle="collapse" data-bs-target="#stuNav" aria-label="Menu"><i class="bi bi-list text-white fs-4"></i></button>
          <div class="collapse navbar-collapse" id="stuNav">
            <ul class="navbar-nav mx-auto gap-1">${links.map(l => `<li class="nav-item"><a class="nav-link ${l.id === page ? 'active' : ''}" href="${l.href}"><i class="bi ${l.i} me-1"></i>${l.t}</a></li>`).join('')}</ul>
            <div class="dropdown">
              <a href="#" class="d-flex align-items-center gap-2 text-white" data-bs-toggle="dropdown">${App.avatar(s.name, 34, s.photo)}<div class="lh-sm d-none d-lg-block"><div class="fw-semi">${App.esc(s.name)}</div><small style="color:#94A3B8">ID ${s.id}</small></div><i class="bi bi-chevron-down small"></i></a>
              <ul class="dropdown-menu dropdown-menu-end">
                <li><a class="dropdown-item" href="profile.html"><i class="bi bi-person me-2"></i>My Profile</a></li>
                <li><hr class="dropdown-divider"></li>
                <li><a class="dropdown-item text-danger" href="../index.html"><i class="bi bi-box-arrow-right me-2"></i>Logout</a></li>
              </ul>
            </div>
          </div>
        </div>
      </nav>`);
    $('body').append(`<footer class="text-center text-muted small py-4 no-print">© ${S.YEAR} ${App.esc(S.school.name)} · Student Portal</footer>`);
  }

  /* ---------- layout: teacher portal ---------- */
  function renderTeacher() {
    const me = S.currentUser(), st = S.findStaff(me.staffId);
    if (!localStorage.getItem('sms_user') || me.role !== 'Teacher') {       // only signed-in teachers
      if (me.role === 'Teacher' || !localStorage.getItem('sms_user')) { location.replace('../index.html'); } 
      else { $('.content').html('<div class="alert alert-warning m-4">The Teacher Portal is for teacher users. <a href="../admin/' + App.esc(S.menuItem(S.can('dashboard', me) ? 'dashboard' : me.menus[0]).href) + '">Go to the admin panel</a></div>'); $.holdReady(true); }
      return;
    }
    App.me = me; App.myStaff = st;
    const page = body.dataset.page;
    const links = [
      { id: 'dashboard', t: 'Dashboard', i: 'bi-house', href: 'dashboard.html' },
      { id: 'attendance', t: 'Class Attendance', i: 'bi-person-check', href: 'attendance.html' },
      { id: 'students', t: 'My Class', i: 'bi-people', href: 'students.html' },
      { id: 'marks', t: 'Marks Entry', i: 'bi-pencil-square', href: 'marks.html' },
      { id: 'holidays', t: 'Holidays', i: 'bi-calendar-event', href: 'holidays.html' },
      { id: 'profile', t: 'My Profile', i: 'bi-person', href: 'profile.html' }
    ];
    $('body').prepend(`
      <nav class="navbar navbar-expand-lg stu-nav">
        <div class="container-xl">
          <a class="navbar-brand" href="dashboard.html">${App.logo(36)}<span>Teacher Portal</span></a>
          <button class="navbar-toggler" data-bs-toggle="collapse" data-bs-target="#tNav" aria-label="Menu"><i class="bi bi-list text-white fs-4"></i></button>
          <div class="collapse navbar-collapse" id="tNav">
            <ul class="navbar-nav mx-auto gap-1">${links.map(l => `<li class="nav-item"><a class="nav-link ${l.id === page ? 'active' : ''}" href="${l.href}"><i class="bi ${l.i} me-1"></i>${l.t}</a></li>`).join('')}</ul>
            <div class="dropdown">
              <a href="#" class="d-flex align-items-center gap-2 text-white" data-bs-toggle="dropdown">${App.avatar(me.name, 34)}<div class="lh-sm d-none d-lg-block"><div class="fw-semi">${App.esc(me.name)}</div><small style="color:#94A3B8">${st ? App.esc(st.designation) + (st.classTeacherOf ? ' · Class teacher ' + App.esc(st.classTeacherOf.replace('|', '-')) : '') : 'Teacher'}</small></div><i class="bi bi-chevron-down small"></i></a>
              <ul class="dropdown-menu dropdown-menu-end">
                <li><a class="dropdown-item" href="profile.html"><i class="bi bi-person me-2"></i>My Profile</a></li>
                <li><hr class="dropdown-divider"></li>
                <li><a class="dropdown-item text-danger js-logout" href="../index.html"><i class="bi bi-box-arrow-right me-2"></i>Logout</a></li>
              </ul>
            </div>
          </div>
        </div>
      </nav>`);
    $('body').append(`<footer class="text-center text-muted small py-4 no-print">© ${S.YEAR} ${App.esc(S.school.name)} · Teacher Portal</footer>`);
    $(document).on('click', '.js-logout', () => S.logout());
  }

  // modals must live directly under <body>: the animated .content wrapper would trap them under the backdrop
  $('.content .modal, main .modal').appendTo('body');
  if (body.dataset.role === 'admin' && S.currentUser().role === 'Teacher' && localStorage.getItem('sms_user')) { location.replace('../teacher/dashboard.html'); $.holdReady(true); }
  else if (body.dataset.role === 'admin') renderAdmin();
  if (body.dataset.role === 'teacher') renderTeacher();
  if (body.dataset.role === 'student') renderStudent();

  $(document).on('click', '#resetDemo', e => {
    e.preventDefault();
    App.confirm('Reset demo data?', 'All collections, uploads and edits made in this browser will be cleared.', 'Reset', 'warning')
      .then(ok => { if (ok) { S.reset(); location.reload(); } });
  });
  $(function () {
    document.querySelectorAll('[data-bs-toggle="tooltip"]').forEach(el => new bootstrap.Tooltip(el));
  });

  /* ---------- Transition UI ---------- */
  const reduceMotion = window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches;

  // smooth page leave: fade content + progress bar, then navigate
  $('body').append('<div id="navProgress" class="no-print"></div>');
  $(document).on('click', 'a[href]', function (e) {
    const href = this.getAttribute('href');
    if (reduceMotion || e.ctrlKey || e.metaKey || e.shiftKey || e.button !== 0 || e.isDefaultPrevented()) return;
    if (!href || href.charAt(0) === '#' || /^(javascript:|mailto:|tel:)/i.test(href)) return;
    if (this.target === '_blank' || this.hasAttribute('download') || this.dataset.bsToggle) return;
    const url = new URL(href, location.href);
    if (url.origin !== location.origin && location.protocol !== 'file:') return;
    if (url.pathname === location.pathname && url.search === location.search && url.hash) return; // same-page anchor
    e.preventDefault();
    document.body.classList.add('page-leave');
    setTimeout(() => { location.href = url.href; }, 170);
  });
  // back/forward cache: undo leave state
  window.addEventListener('pageshow', () => document.body.classList.remove('page-leave'));

  // stagger cards/rows that page scripts render
  App.animateIn = function (root) {
    if (reduceMotion) return;
    const $items = $(root || '.content').find('.row > [class*="col"] > .card, .content > .card, .content > .row > [class*="col"]:not(:has(.card)), .page-head, .alert')
      .not('.anim-done').slice(0, 24);
    $items.each(function (i) { this.style.setProperty('--i', i); void this.offsetWidth; $(this).addClass('anim-in anim-done'); });
    $('.kpi').closest('.card').addClass('kpi-card');
  };

  // count-up for KPI numbers ("৳1,25,000", "342")
  App.countUp = function (el, ms) {
    const txt = el.textContent, m = txt.match(/[\d,]+(\.\d+)?/);
    if (!m || reduceMotion) return;
    const target = parseFloat(m[0].replace(/,/g, ''));
    if (!isFinite(target) || target === 0) return;
    const dec = m[1] ? m[1].length - 1 : 0, pre = txt.slice(0, m.index), post = txt.slice(m.index + m[0].length);
    const fmt = v => v.toLocaleString('en-IN', { minimumFractionDigits: dec, maximumFractionDigits: dec });
    const t0 = performance.now(), dur = ms || 900;
    (function step(now) {
      const p = Math.min(1, (now - t0) / dur), e = 1 - Math.pow(1 - p, 3);
      el.textContent = pre + fmt(target * e) + post;
      if (p < 1) requestAnimationFrame(step); else el.textContent = txt;
    })(t0);
  };

  // flash an element after its value changes
  App.flash = el => $(el).removeClass('flash').each(function () { void this.offsetWidth; }).addClass('flash');

  // run after page scripts have rendered
  $(window).on('load', () => {
    App.animateIn();
    document.querySelectorAll('.kpi-value').forEach(el => App.countUp(el));
  });
  // re-animate when DataTables redraws (paging / filter)
  $(document).on('draw.dt', (e, settings) => {
    if (reduceMotion) return;
    const $t = $(settings.nTable).removeClass('anim-rows');
    void settings.nTable.offsetWidth;
    $t.addClass('anim-rows');
  });
})(jQuery, window);
