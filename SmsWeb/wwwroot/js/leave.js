/* Olympious SMS – leave calendars
   1. Range picker inside the apply-for-leave form (form[data-leave-form][data-cal]): click the first and last day,
      weekends / holidays are greyed (not counted), the staff member's other leave is marked, quick buttons.
   2. Month calendar (div[data-leave-cal][data-src]): who is on leave each day, holidays, pending vs approved;
      clicking a leave shows its details (office: approve / reject / cancel), clicking a day raises "leavecal:day". */
(function () {
  const MON = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
  const DOW = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
  const TONES = ['#2563EB', '#0D9488', '#7C3AED', '#DB2777', '#EA580C', '#0284C7', '#16A34A', '#B45309'];
  const pad = n => String(n).padStart(2, '0');
  const ymd = d => `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
  const parse = s => { const [y, m, d] = s.split('-').map(Number); return new Date(y, m - 1, d); };
  const add = (d, n) => { const x = new Date(d); x.setDate(x.getDate() + n); return x; };
  const nice = s => { const d = parse(s); return `${pad(d.getDate())} ${MON[d.getMonth()].slice(0, 3)} ${d.getFullYear()}`; };
  const esc = s => App.esc(s);
  const tone = id => TONES[(id || 0) % TONES.length];

  /** Facts about one day from the loaded calendar data. */
  function dayInfo(data, s) {
    const d = parse(s), hol = data.holidays.find(h => h.date === s);
    const weekend = !data.schoolDays.includes(d.getDay());
    return { hol, weekend, off: !!hol || weekend, leaves: data.leaves.filter(l => l.from <= s && l.to >= s) };
  }
  /** Months grid: Sunday-first weeks covering the month. */
  function monthCells(first) {
    const start = add(first, -first.getDay()), cells = [];
    for (let i = 0; i < 42; i++) { const d = add(start, i); if (i >= 35 && d.getMonth() !== first.getMonth()) break; cells.push(d); }
    return cells;
  }
  function fetchRange(url, first, extra) {
    const cells = monthCells(first);
    return $.getJSON(url, Object.assign({ from: ymd(cells[0]), to: ymd(cells[cells.length - 1]) }, extra || {}));
  }

  /* ======================= 1. range picker in the apply form ======================= */
  function picker(form) {
    const $f = $(form), url = form.dataset.cal, min = $f.find('#lfFrom').attr('min') || '';
    const $box = $('<div class="lp" aria-label="Pick the leave dates"></div>').insertBefore($f.find('#lfPrev').closest('.col-12'));
    $box.wrap('<div class="col-12"></div>');
    let first = new Date(), data = null, req = 0, hover = null;
    first = new Date(first.getFullYear(), first.getMonth(), 1);
    const val = id => $f.find(id).val();
    const staff = () => val('#lfStaff');

    function load() {
      const n = ++req;
      $box.addClass('busy');
      fetchRange(url, first, { staffId: staff() || '' }).done(r => { if (n === req) { data = r; render(); } }).always(() => n === req && $box.removeClass('busy'));
    }
    function set(from, to) {
      $f.find('#lfFrom').val(from || ''); $f.find('#lfTo').val(to || from || '');
      $f.find('#lfFrom').trigger('change');
    }
    function render() {
      if (!data) return;
      const from = val('#lfFrom'), to = val('#lfTo') || from, picking = from && to === from && $box.data('picking');
      const end = picking && hover && hover > from ? hover : to;
      let counted = 0;
      const cells = monthCells(first).map(d => {
        const s = ymd(d), i = dayInfo(data, s), other = d.getMonth() !== first.getMonth(), dis = min && s < min;
        const inR = from && s >= from && s <= end, mine = i.leaves;
        if (inR && !i.off) counted++;
        const cls = ['lp-d', other ? 'other' : '', i.off ? 'off' : '', i.hol ? 'hol' : '', dis ? 'dis' : '', s === data.today ? 'today' : '',
          inR ? 'in' : '', s === from ? 'start' : '', s === end && from ? 'end' : ''].filter(Boolean).join(' ');
        const tip = [nice(s), i.hol ? i.hol.title : i.weekend ? 'Weekend – not counted' : '', ...mine.map(l => `${l.type} (${l.status})`)].filter(Boolean).join(' · ');
        const dots = mine.map(l => `<i class="lp-dot ${l.status === 'Pending' ? 'p' : 'a'}"></i>`).join('');
        return `<button type="button" class="${cls}" data-d="${s}" ${dis ? 'disabled' : ''} title="${esc(tip)}">${d.getDate()}${dots ? `<span class="lp-dots">${dots}</span>` : ''}</button>`;
      }).join('');
      $box.html(`
        <div class="lp-top">
          <button type="button" class="btn btn-light btn-xs lp-nav" data-m="-1" aria-label="Previous month"><i class="bi bi-chevron-left"></i></button>
          <div class="lp-title">${MON[first.getMonth()]} ${first.getFullYear()}</div>
          <button type="button" class="btn btn-light btn-xs lp-nav" data-m="1" aria-label="Next month"><i class="bi bi-chevron-right"></i></button>
          <div class="lp-quick ms-auto">
            <button type="button" class="btn btn-soft btn-xs" data-q="today">Today</button>
            <button type="button" class="btn btn-soft btn-xs" data-q="tomorrow">Tomorrow</button>
            <button type="button" class="btn btn-soft btn-xs" data-q="next">Next week</button>
          </div>
        </div>
        <div class="lp-grid">${DOW.map((w, k) => `<div class="lp-h ${data.schoolDays.includes(k) ? '' : 'we'}">${w.slice(0, 2)}</div>`).join('')}${cells}</div>
        <div class="lp-foot">
          <span>${from ? (picking ? `<b>${nice(from)}</b> → click the last day` : `<b>${nice(from)}</b>${to !== from ? ` → <b>${nice(to)}</b>` : ''}`) : 'Click the first day of the leave'}</span>
          <span class="ms-auto lp-legend"><i class="lp-sw off"></i>Weekend / holiday <i class="lp-dot a"></i>Approved <i class="lp-dot p"></i>Pending</span>
        </div>`);
    }
    /* next school week: the first school day after the coming weekend, up to the last school day before the next one */
    function weekFrom(d) {
      const sd = data.schoolDays; let s = add(d, 1), guard = 0;
      while (sd.includes(s.getDay()) && guard++ < 7) s = add(s, 1);         // skip the rest of this week
      while (!sd.includes(s.getDay()) && guard++ < 14) s = add(s, 1);       // skip the weekend
      let e = s; while (sd.includes(add(e, 1).getDay()) && guard++ < 21) e = add(e, 1);
      return [ymd(s), ymd(e)];
    }
    $box.on('click', '.lp-nav', function () { first = new Date(first.getFullYear(), first.getMonth() + +this.dataset.m, 1); load(); });
    $box.on('click', '[data-q]', function () {
      const t = parse(data.today), q = this.dataset.q;
      const [a, b] = q === 'today' ? [ymd(t), ymd(t)] : q === 'tomorrow' ? [ymd(add(t, 1)), ymd(add(t, 1))] : weekFrom(t);
      $box.data('picking', false); jump(a); set(a, b);
    });
    $box.on('click', '.lp-d', function () {
      const s = this.dataset.d, from = val('#lfFrom');
      if ($box.data('picking') && from && s >= from) { $box.data('picking', false); set(from, s); }
      else { $box.data('picking', true); set(s, s); }
      if (parse(s).getMonth() !== first.getMonth()) jump(s); else render();
    });
    $box.on('mouseover', '.lp-d', function () { if ($box.data('picking')) { hover = this.dataset.d; render(); } });
    $box.on('mouseleave', () => { hover = null; render(); });
    function jump(s) { const d = parse(s), f = new Date(d.getFullYear(), d.getMonth(), 1); if (f.getTime() !== first.getTime()) { first = f; load(); } }
    // typing in the date boxes moves the calendar too
    $f.on('change', '#lfFrom, #lfTo', () => { const v = val('#lfFrom'); if (v) jump(v); render(); });
    $f.on('change', '#lfStaff', load);
    $f.closest('.modal').on('show.bs.modal', () => { $box.data('picking', false); first = new Date(new Date().getFullYear(), new Date().getMonth(), 1); setTimeout(load, 0); });
    form.leavePick = (s) => { $box.data('picking', true); jump(s); set(s, s); };
    load();
  }

  /* ======================= 2. month calendar ======================= */
  function calendar(el) {
    const $c = $(el), url = el.dataset.src, office = el.dataset.office === '1';
    let first = new Date(); first = new Date(first.getFullYear(), first.getMonth(), 1);
    let data = null, req = 0;
    const staffSel = el.dataset.staffFilter ? $(el.dataset.staffFilter) : $();

    function load() {
      const n = ++req; $c.addClass('busy');
      fetchRange(url, first, { staffId: staffSel.val() || '' }).done(r => { if (n === req) { data = r; render(); } })
        .fail(() => $c.find('.lc-grid').html('<div class="text-danger p-3">Could not load the calendar.</div>')).always(() => n === req && $c.removeClass('busy'));
    }
    function chip(l) {
      return `<button type="button" class="lc-chip ${l.status === 'Pending' ? 'pend' : ''}" style="--t:${tone(l.typeId)}" data-id="${l.id}" title="${esc(`${l.name} · ${l.type} · ${l.range} (${l.status})`)}">${l.status === 'Pending' ? '<i class="bi bi-hourglass-split"></i>' : ''}${esc(office ? l.name : l.type)}</button>`;
    }
    function render() {
      const inMonth = s => parse(s).getMonth() === first.getMonth();
      let staffDays = 0;
      const cells = monthCells(first).map(d => {
        const s = ymd(d), i = dayInfo(data, s), other = !inMonth(s);
        const list = i.off ? [] : i.leaves;                     // leave is not counted on off days
        if (!other) staffDays += list.filter(l => l.status === 'Approved').length;
        const show = list.slice(0, 3), more = list.length - show.length;
        return `<div class="lc-cell ${other ? 'other' : ''} ${i.weekend ? 'weekend' : ''} ${i.hol ? 'holiday' : ''} ${s === data.today ? 'today' : ''} ${!i.off ? 'school' : ''}" data-d="${s}">
          <div class="lc-top"><span class="lc-d">${d.getDate()}</span>${list.length ? `<span class="lc-n" title="${list.length} on leave">${list.length}</span>` : ''}</div>
          ${i.hol ? `<span class="cal-tag t-${esc((i.hol.type || 'other').toLowerCase())}">${esc(i.hol.title)}</span>` : ''}
          ${show.map(chip).join('')}${more > 0 ? `<button type="button" class="lc-more" data-d="${s}">+${more} more</button>` : ''}
        </div>`;
      }).join('');
      const inThis = data.leaves.filter(l => l.to >= ymd(first) && l.from <= ymd(new Date(first.getFullYear(), first.getMonth() + 1, 0)));
      const pend = inThis.filter(l => l.status === 'Pending').length;
      const types = [...new Map(inThis.map(l => [l.typeId, l.type])).entries()];
      $c.find('.lc-title').text(`${MON[first.getMonth()]} ${first.getFullYear()}`);
      $c.find('.lc-grid').html(DOW.map((w, k) => `<div class="lc-h ${data.schoolDays.includes(k) ? '' : 'we'}">${w}</div>`).join('') + cells);
      $c.find('.lc-sum').html(`<span><b>${staffDays}</b> staff-day${staffDays === 1 ? '' : 's'} on approved leave</span>${pend ? `<span class="text-warning-emphasis"><i class="bi bi-hourglass-split me-1"></i><b>${pend}</b> waiting for approval</span>` : ''}
        <span class="ms-auto d-flex flex-wrap gap-2">${types.map(([id, n]) => `<span class="lc-key" style="--t:${tone(id)}">${esc(n)}</span>`).join('')}<span class="lc-key pend">Pending</span></span>`);
    }
    function details(l) {
      const pending = l.status === 'Pending', approved = l.status === 'Approved';
      Swal.fire({
        title: esc(l.name), icon: undefined,
        html: `<div class="text-start small">
          <div class="mb-1"><span class="badge" style="background:${tone(l.typeId)}">${esc(l.type)}</span> <span class="badge bs-${pending ? 'warning' : 'success'}">${l.status}</span>${l.paid ? '' : ' <span class="badge bs-danger">Unpaid</span>'}</div>
          <div><b>${esc(l.range)}</b> · ${l.days} school day${l.days === 1 ? '' : 's'}</div>
          ${office ? `<div class="text-muted">${esc(l.staffId)} · ${esc(l.designation || '')}</div>` : ''}
          <div class="mt-2">${esc(l.reason)}</div>
          <div class="text-muted mt-1">Applied by ${esc(l.appliedBy)}${l.self ? ' (self)' : ''}</div></div>`,
        showConfirmButton: office && pending, confirmButtonText: '<i class="bi bi-check-lg"></i> Approve', confirmButtonColor: '#16A34A',
        showDenyButton: office && (pending || approved), denyButtonText: pending ? '<i class="bi bi-x-lg"></i> Reject' : 'Cancel leave', denyButtonColor: pending ? '#DC2626' : '#475569',
        showCancelButton: true, cancelButtonText: 'Close'
      }).then(r => {
        const d = { id: l.id, who: l.name, what: `${l.days} day(s) ${l.type}, ${l.range}` };
        if (r.isConfirmed) window.leaveAct(Object.assign(d, { act: 'Approve' }));
        else if (r.isDenied) window.leaveAct(Object.assign(d, { act: pending ? 'Reject' : 'Cancel' }));
      });
    }
    $c.html(`<div class="lc-bar">
        <button type="button" class="btn btn-light btn-sm lc-nav" data-m="-1" aria-label="Previous month"><i class="bi bi-chevron-left"></i></button>
        <button type="button" class="btn btn-light btn-sm lc-nav" data-m="0">Today</button>
        <button type="button" class="btn btn-light btn-sm lc-nav" data-m="1" aria-label="Next month"><i class="bi bi-chevron-right"></i></button>
        <h5 class="lc-title mb-0 ms-2"></h5><span class="spinner-border spinner-border-sm text-primary lc-spin ms-2" role="status"></span>
        <div class="ms-auto lc-tools"></div></div>
      <div class="lc-grid"></div><div class="lc-sum"></div>`);
    if (staffSel.length) staffSel.appendTo($c.find('.lc-tools')).removeClass('d-none').on('change', load);
    $c.on('click', '.lc-nav', function () { const m = +this.dataset.m; const t = new Date(); first = m === 0 ? new Date(t.getFullYear(), t.getMonth(), 1) : new Date(first.getFullYear(), first.getMonth() + m, 1); load(); });
    $c.on('click', '.lc-chip', function (e) { e.stopPropagation(); details(data.leaves.find(l => l.id === +this.dataset.id)); });
    $c.on('click', '.lc-more', function (e) {
      e.stopPropagation();
      const s = this.dataset.d, list = dayInfo(data, s).leaves;
      Swal.fire({ title: nice(s), html: `<div class="d-flex flex-column gap-1 text-start lc-list">${list.map(chip).join('')}</div>`, showConfirmButton: false, showCloseButton: true,
        didOpen: p => $(p).on('click', '.lc-chip', function () { details(list.find(l => l.id === +this.dataset.id)); }) });
    });
    $c.on('click', '.lc-cell.school:not(.other)', function () { $c.trigger('leavecal:day', [this.dataset.d]); });
    el.reload = load;
    load();
  }

  $(function () {
    $('form[data-leave-form][data-cal]').each(function () { picker(this); });
    $('[data-leave-cal]').each(function () { calendar(this); });
  });
})();
