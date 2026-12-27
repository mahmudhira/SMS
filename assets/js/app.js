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
    const map = { Paid: 'success', Clear: 'success', Eligible: 'success', Active: 'success', Promoted: 'teal', Partial: 'warning', Due: 'danger', Overdue: 'danger', Blocked: 'danger', Waived: 'secondary', Upcoming: 'info', Inactive: 'secondary', Override: 'violet' };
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

  /* ---------- layout: admin ---------- */
  const adminMenu = [
    { h: 'Main' },
    { id: 'dashboard', t: 'Dashboard', i: 'bi-grid-1x2', href: 'dashboard.html' },
    { id: 'collection', t: 'Fee Collection', i: 'bi-cash-coin', href: 'collection.html' },
    { h: 'Students' },
    { id: 'students', t: 'Student List', i: 'bi-people', href: 'students.html' },
    { id: 'student-form', t: 'Add Student', i: 'bi-person-plus', href: 'student-form.html' },
    { id: 'student-bulk', t: 'Bulk Add Students', i: 'bi-file-earmark-spreadsheet', href: 'student-bulk.html' },
    { id: 'promotion', t: 'Promotion', i: 'bi-arrow-up-circle', href: 'promotion.html' },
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
    { h: 'System' },
    { id: 'settings', t: 'Settings', i: 'bi-gear', href: 'settings.html' }
  ];

  function renderAdmin() {
    const page = body.dataset.page;
    const nav = adminMenu.map(m => m.h ? `<div class="sb-head">${m.h}</div>` :
      `<a class="sb-link ${m.id === page ? 'active' : ''}" href="${m.href}" title="${m.t}"><i class="bi ${m.i}"></i><span>${m.t}</span></a>`).join('');
    $('body').prepend(`
      <aside class="sidebar" aria-label="Main navigation">
        <div class="sb-brand"><div class="sb-logo">${App.esc(S.school.short)}</div><div class="sb-text"><strong>${App.esc(S.school.name)}</strong><small>School Management</small></div></div>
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
            <a href="#" class="tb-user" data-bs-toggle="dropdown">${App.avatar('Admin User', 34)}<div class="d-none d-md-block lh-sm"><div class="fw-semi">Admin User</div><small class="text-muted">Super Admin</small></div><i class="bi bi-chevron-down small text-muted"></i></a>
            <ul class="dropdown-menu dropdown-menu-end">
              <li><a class="dropdown-item" href="settings.html"><i class="bi bi-gear me-2"></i>Settings</a></li>
              <li><a class="dropdown-item" href="#" id="resetDemo"><i class="bi bi-arrow-counterclockwise me-2"></i>Reset demo data</a></li>
              <li><hr class="dropdown-divider"></li>
              <li><a class="dropdown-item text-danger" href="../index.html"><i class="bi bi-box-arrow-right me-2"></i>Logout</a></li>
            </ul>
          </div>
        </div>
      </header>`);
    $('.main').append(`<footer class="app-footer d-flex justify-content-between no-print"><span>© ${S.YEAR} ${App.esc(S.school.name)}</span><span>School Management System v1.0</span></footer>`);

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
      { id: 'profile', t: 'Profile', i: 'bi-person', href: 'profile.html' }
    ];
    $('body').prepend(`
      <nav class="navbar navbar-expand-lg stu-nav">
        <div class="container-xl">
          <a class="navbar-brand" href="dashboard.html"><span class="sb-logo" style="width:34px;height:34px">${App.esc(S.school.short)}</span><span>Student Portal</span></a>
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

  if (body.dataset.role === 'admin') renderAdmin();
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
