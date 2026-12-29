/* Olympious SMS – shared client helpers (server-rendered pages) */
window.App = (function () {
  const App = {};
  App.toast = (title, icon = 'success') => Swal.fire({ toast: true, position: 'bottom-end', icon, title, showConfirmButton: false, timer: 2600, timerProgressBar: true });
  App.money = n => '৳ ' + Math.round(Number(n) || 0).toLocaleString('en-IN');
  App.esc = s => String(s ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  App.dt = (sel, opts) => $(sel).DataTable($.extend(true, {
    pageLength: 25, lengthMenu: [10, 25, 50, 100], autoWidth: false,
    language: { search: '', searchPlaceholder: 'Search…', emptyTable: 'No records found', zeroRecords: 'No matching records' }
  }, opts || {}));
  /** Text of a table cell for export: data-export wins; avatars, buttons and icons are left out; lines are joined with " · ". */
  App.cellText = el => {
    const $c = $(el);
    if ($c.is('[data-export]')) return String($c.attr('data-export'));
    const c = el.cloneNode(true);
    $(c).find('.avatar, img, button, .btn, .no-export, script').remove();
    $(c).find('div, br, p').each((_, d) => d.insertAdjacentText('beforebegin', '\n'));
    return c.textContent.split('\n').map(s => s.replace(/\s+/g, ' ').trim()).filter(Boolean).join(' · ');
  };
  /** Rows of a table section as a grid (colspan filled with blanks). */
  const grid = trs => trs.map(tr => { const out = []; $(tr).children('th,td').each((_, c) => { out.push(App.cellText(c)); for (let k = 1; k < (c.colSpan || 1); k++) out.push(''); }); return out; });
  /** Collects head and body rows of a table: only rows that pass the table search, in table order; skips .no-export columns. */
  App.tableData = sel => {
    if (App.exportSources[sel]) return App.exportSources[sel]();
    const $t = $(sel), dt = $.fn.dataTable.isDataTable(sel) ? $(sel).DataTable() : null;
    const head = grid($t.find('thead tr').last().toArray())[0] || [];
    const ths = $t.find('thead tr').last().children('th,td').toArray();
    const skip = new Set(); let col = 0;
    ths.forEach(th => { for (let k = 0; k < (th.colSpan || 1); k++) { if ($(th).hasClass('no-export')) skip.add(col); col++; } });
    const keep = r => r.filter((_, i) => !skip.has(i));
    const body = grid(dt ? dt.rows({ search: 'applied', order: 'applied' }).nodes().toArray() : $t.find('tbody tr').toArray()).filter(r => r.length > 1);
    const foot = grid($t.find('tfoot tr').toArray());
    return { head: keep(head), rows: body.map(keep), foot: foot.map(keep) };
  };
  /** Pages may hand over clean data for a table: App.exportSources['#tbl'] = () => ({ head, rows, foot }). */
  App.exportSources = {};
  const money = t => { const n = String(t).replace(/[৳,\s−-]/g, ''); return /৳/.test(t) && /^\d+(\.\d+)?$/.test(n) ? (/[−-]/.test(t) ? -n : +n) : t; };
  /** Export a table to Excel (.xlsx). */
  App.exportTable = (sel, file, title) => {
    const d = App.tableData(sel), aoa = [];
    if (title) aoa.push([title], []);
    aoa.push(d.head, ...d.rows.map(r => r.map(money)), ...(d.foot || []).map(r => r.map(money)));
    App.exportAOA(aoa, file || 'export.xlsx');
    App.toast('Excel exported');
  };
  const pdfLibs = () => window.jspdf ? Promise.resolve() : new Promise((ok, bad) => {
    const add = src => new Promise((r, b) => { const s = document.createElement('script'); s.src = src; s.onload = r; s.onerror = b; document.head.appendChild(s); });
    add('https://cdnjs.cloudflare.com/ajax/libs/jspdf/2.5.1/jspdf.umd.min.js').then(() => add('https://cdnjs.cloudflare.com/ajax/libs/jspdf-autotable/3.8.2/jspdf.plugin.autotable.min.js')).then(ok, bad);
  });
  /** The school logo as a JPEG data URL on white (jsPDF cannot read webp), loaded once. */
  let logoPng;
  const pdfLogo = () => logoPng || (logoPng = new Promise(ok => {
    const img = new Image();
    img.onload = () => { const c = document.createElement('canvas'); c.width = c.height = 240; const g = c.getContext('2d'); g.fillStyle = '#fff'; g.fillRect(0, 0, 240, 240); g.drawImage(img, 0, 0, 240, 240); try { ok(c.toDataURL('image/jpeg', .92)); } catch { ok(null); } };
    img.onerror = () => ok(null);
    img.src = document.body.dataset.logo || '/img/logo-512.webp';
  }));
  /** Export a table to PDF (A4, landscape when wide) with the school logo, name, address, title, date and page numbers. */
  App.exportPdf = (sel, file, title) => Promise.all([pdfLibs(), pdfLogo()]).then(([, logo]) => {
    const d = App.tableData(sel), clean = r => r.map(v => String(v ?? '').replace(/৳\s?/g, 'Tk ').replace(/−/g, '-').replace(/[^\x00-\xFF–—•…’‘“”]/g, ''));
    const wide = d.head.length > 6, doc = new window.jspdf.jsPDF({ orientation: wide ? 'landscape' : 'portrait', unit: 'pt', format: 'a4', compress: true });
    const school = document.body.dataset.school || $('.sb-brand strong').first().text().trim() || 'School', sub = clean([document.body.dataset.schoolSub || ''])[0], W = doc.internal.pageSize.getWidth();
    const amt = new Set(d.amt || []); if (!d.amt) $(sel).find('thead tr').last().children('th').filter((_, th) => !$(th).hasClass('no-export')).each((i, th) => { if ($(th).hasClass('amt')) amt.add(i); });
    doc.autoTable({
      head: [clean(d.head)], body: d.rows.map(clean), foot: (d.foot || []).map(clean), showFoot: 'lastPage',
      margin: { top: 92, left: 30, right: 30, bottom: 36 }, theme: 'grid',
      styles: { fontSize: wide ? 7.5 : 8.5, cellPadding: 4, lineColor: [226, 232, 240], lineWidth: .5, textColor: [30, 41, 59] },
      headStyles: { fillColor: [30, 58, 138], textColor: 255, fontStyle: 'bold' },
      footStyles: { fillColor: [241, 245, 249], textColor: [15, 23, 42], fontStyle: 'bold' },
      alternateRowStyles: { fillColor: [248, 250, 252] },
      didParseCell: c => { if (amt.has(c.column.index)) c.cell.styles.halign = 'right'; },
      didDrawPage: () => {
        // letterhead: logo, school name and address centred, report title under a rule
        if (logo) doc.addImage(logo, 'JPEG', 30, 18, 50, 50, 'logo');
        doc.setFontSize(15); doc.setFont(undefined, 'bold'); doc.setTextColor(30, 58, 138); doc.text(school, W / 2, 36, { align: 'center' });
        doc.setFontSize(8.5); doc.setFont(undefined, 'normal'); doc.setTextColor(90); if (sub) doc.text(sub, W / 2, 50, { align: 'center' });
        doc.setFontSize(11); doc.setFont(undefined, 'bold'); doc.setTextColor(15, 23, 42); doc.text(clean([title || ''])[0], W / 2, 66, { align: 'center' });
        doc.setDrawColor(30, 58, 138); doc.setLineWidth(1); doc.line(30, 76, W - 30, 76);
        doc.setFontSize(7.5); doc.setFont(undefined, 'normal'); doc.setTextColor(100); doc.text('Printed ' + new Date().toLocaleString('en-GB'), W - 30, 30, { align: 'right' });
        doc.text('Page ' + doc.internal.getNumberOfPages(), W - 30, doc.internal.pageSize.getHeight() - 16, { align: 'right' }); doc.setTextColor(0);
      }
    });
    doc.save((file || 'export.xlsx').replace(/\.xlsx$/i, '') + '.pdf');
    App.toast('PDF exported');
  }).catch(() => App.toast('Could not load the PDF library. Check the internet connection.', 'error'));
  /** Page loader: a progress bar on top, a soft overlay with a spinner (only if the page takes a moment) and a spinner in the clicked button. */
  let loadTimer, safety;
  App.loading = (form, btn) => {
    const $l = $('#appLoader');
    if (!$l.length || $l.hasClass('on')) return;
    $l.addClass('on'); document.body.classList.add('is-loading');
    loadTimer = setTimeout(() => $l.addClass('slow'), 350);
    safety = setTimeout(App.loaded, 20000); // never stay stuck
    const b = btn || (form && form.querySelector('button[type=submit], button:not([type])'));
    if (b && !b.classList.contains('btn-close')) {
      b.dataset.html = b.innerHTML; b.style.width = b.offsetWidth + 'px';
      b.innerHTML = '<span class="spinner-border spinner-border-sm"></span>';
      b.classList.add('is-busy'); setTimeout(() => { b.disabled = true; }, 0);
    }
  };
  App.loaded = () => {
    clearTimeout(loadTimer); clearTimeout(safety);
    $('#appLoader').removeClass('on slow'); document.body.classList.remove('is-loading');
    $('.is-busy').each((_, b) => { b.innerHTML = b.dataset.html; b.disabled = false; b.style.width = ''; b.classList.remove('is-busy'); });
  };
  /** Array-of-arrays to an .xlsx file. */
  App.exportAOA = (aoa, file, sheet) => {
    const ws = XLSX.utils.aoa_to_sheet(aoa);
    ws['!cols'] = (aoa[0] || []).map((_, i) => ({ wch: Math.min(40, Math.max(10, ...aoa.map(r => String(r[i] === undefined ? '' : r[i]).length + 2))) }));
    const wb = XLSX.utils.book_new();
    XLSX.utils.book_append_sheet(wb, ws, (sheet || 'Sheet1').slice(0, 30));
    XLSX.writeFile(wb, file);
  };
  return App;
})();

$(function () {
  const body = document.body;
  // sidebar
  if (localStorage.getItem('sms_ui_collapsed') === '1') body.classList.add('sb-collapsed');
  // sidebar groups: accordion – opening one group closes the others
  $('.sb-group-btn').on('click', function () {
    const $g = $(this).closest('.sb-group'), open = !$g.hasClass('open');
    $('.sb-group.open').not($g).removeClass('open').find('.sb-group-btn').attr('aria-expanded', 'false');
    $g.toggleClass('open', open); $(this).attr('aria-expanded', open ? 'true' : 'false');
  });
  // keep the active link in view when the menu is long
  const act = document.querySelector('.sb-nav .sb-link.active'); if (act) act.scrollIntoView({ block: 'nearest' });
  $('#sbToggle').on('click', () => {
    if (window.innerWidth < 992) body.classList.toggle('sb-open');
    else { body.classList.toggle('sb-collapsed'); localStorage.setItem('sms_ui_collapsed', body.classList.contains('sb-collapsed') ? '1' : '0'); }
  });
  $('.sb-backdrop').on('click', () => body.classList.remove('sb-open'));
  // modals inside animated content would sit under the backdrop
  $('.content .modal').appendTo('body');

  // tables
  $('table.js-dt').each(function () {
    const o = this.getAttribute('data-order');
    App.dt(this, { order: o ? JSON.parse(String(o).replace(/'/g, '"')) : [], paging: $(this).data('paging') !== false, columnDefs: [{ targets: 'no-sort', orderable: false }] });
  });
  // export buttons: <button data-export="#tbl" data-file="x.xlsx" data-title="..."> become an Excel / PDF menu
  $('[data-export]').each(function () {
    const $b = $(this), sel = $b.attr('data-export'), file = $b.attr('data-file'), title = $b.attr('data-title') || document.title.split('·')[0].trim();
    $b.removeAttr('data-export').addClass('dropdown-toggle').attr({ 'data-bs-toggle': 'dropdown', type: 'button', 'aria-expanded': 'false' }).wrap('<div class="dropdown d-inline-block"></div>');
    $('<ul class="dropdown-menu dropdown-menu-end shadow-sm"><li><button type="button" class="dropdown-item" data-x="xlsx"><i class="bi bi-file-earmark-excel text-success me-2"></i>Excel (.xlsx)</button></li><li><button type="button" class="dropdown-item" data-x="pdf"><i class="bi bi-file-earmark-pdf text-danger me-2"></i>PDF</button></li></ul>')
      .insertAfter($b).on('click', '[data-x]', function () { this.dataset.x === 'pdf' ? App.exportPdf(sel, file, title) : App.exportTable(sel, file, title); });
  });
  $(document).on('click', '[data-print]', () => window.print());

  // confirm before submitting: <form data-confirm="Are you sure?">  /  <button data-confirm="...">
  $(document).on('submit', 'form[data-confirm]', function (e) {
    if (this.dataset.ok) return;
    e.preventDefault();
    const f = this;
    Swal.fire({ title: f.dataset.confirm, text: f.dataset.confirmText || '', icon: f.dataset.icon || 'question', showCancelButton: true, confirmButtonText: f.dataset.confirmBtn || 'Yes, continue', confirmButtonColor: '#1E3A8A' })
      .then(r => { if (r.isConfirmed) { f.dataset.ok = '1'; App.loading(f); f.submit(); } });
  });
  // auto-submit selects: <select data-autosubmit>
  $(document).on('change', '[data-autosubmit]', function () { App.loading(this.form); this.form.submit(); });

  // loader on every page change: form posts / searches and normal links (not new tabs, downloads, # links, modals or menus)
  $('body').append('<div id="appLoader" aria-hidden="true"><div class="al-bar"></div><div class="al-veil"><div class="al-box"><span class="al-ring"></span><span>Loading…</span></div></div></div>');
  document.addEventListener('submit', e => setTimeout(() => {
    const f = e.target;
    if (e.defaultPrevented || f.target === '_blank' || f.hasAttribute('data-no-loader')) return;
    App.loading(f, e.submitter);
  }, 0));
  document.addEventListener('click', e => {
    const a = e.target.closest('a[href]');
    if (!a || e.button !== 0 || e.ctrlKey || e.metaKey || e.shiftKey || e.altKey) return;
    const href = a.getAttribute('href');
    if (!href || href.startsWith('#') || href.startsWith('javascript:') || href.startsWith('mailto:') || href.startsWith('tel:') || a.target === '_blank' || a.hasAttribute('download')
      || a.hasAttribute('data-bs-toggle') || a.hasAttribute('data-no-loader') || a.origin !== location.origin) return;
    if (a.pathname === location.pathname && a.search === location.search && a.hash) return;
    setTimeout(() => { if (!e.defaultPrevented) App.loading(); }, 0);
  });
  // top bar quick search: suggestions while typing; arrow keys + Enter, or click a student to open fee collection
  (function () {
    const $f = $('#tbSearch'); if (!$f.length) return;
    const $in = $f.find('input'), $s = $f.find('.tb-sugg'); let timer, items = [], cur = -1, req = 0;
    const go = id => { $in.val(id); App.loading($f[0], $f.find('.tb-go')[0]); location.href = '/Admin/Collection?id=' + encodeURIComponent(id); };
    const hi = i => { cur = i; $s.children('.dropdown-item').removeClass('active').eq(i).addClass('active'); };
    const show = list => {
      items = list; cur = -1;
      if (!list.length) { $s.html('<div class="dropdown-item-text small text-muted">No student found. Press Enter to search the list.</div>').addClass('show'); return; }
      $s.html(list.map((r, i) => `<a href="#" class="dropdown-item" data-i="${i}"><div class="d-flex align-items-center gap-2"><span class="mono fw-semi">${App.esc(r.id)}</span><span class="text-truncate">${App.esc(r.name)}</span>${r.status !== 'Active' ? '<span class="badge bs-secondary ms-auto">Inactive</span>' : ''}</div><div class="small text-muted">${App.esc(r.cls)} · Roll ${r.roll}${r.shift ? ' · ' + App.esc(r.shift) : ''}${r.phone ? ' · ' + App.esc(r.phone) : ''}</div></a>`).join('')).addClass('show');
    };
    $in.on('input', () => {
      clearTimeout(timer); const q = $in.val().trim();
      if (q.length < 2) { $s.removeClass('show'); items = []; return; }
      timer = setTimeout(() => { const n = ++req; $.getJSON('/Admin/Collection?handler=Find', { q }).done(r => { if (n === req && $in.val().trim() === q) show(r); }); }, 200);
    });
    $in.on('keydown', e => {
      if (!$s.hasClass('show') || !items.length) return;
      if (e.key === 'ArrowDown') { e.preventDefault(); hi(Math.min(items.length - 1, cur + 1)); }
      else if (e.key === 'ArrowUp') { e.preventDefault(); hi(Math.max(0, cur - 1)); }
      else if (e.key === 'Escape') $s.removeClass('show');
    });
    $f.on('submit', e => {
      const q = $in.val().trim();
      if (!q) { e.preventDefault(); return App.toast('Type a Student ID or name', 'warning'); }
      // a highlighted or the only / exact match opens that student; anything else is searched in the student list
      const pick = cur >= 0 ? items[cur] : items.length === 1 ? items[0] : items.find(r => r.id.toLowerCase() === q.toLowerCase());
      if (pick) { e.preventDefault(); go(pick.id); }
    });
    $s.on('mousedown', '.dropdown-item[data-i]', e => { e.preventDefault(); go(items[+e.currentTarget.dataset.i].id); });
    $in.on('blur', () => setTimeout(() => $s.removeClass('show'), 150)).on('focus', () => { if (items.length) $s.addClass('show'); });
    $(document).on('keydown', e => { if (e.key === '/' && !$(e.target).is('input, textarea, select, [contenteditable]')) { e.preventDefault(); $in.trigger('focus'); } });
  })();
  // coming back with the browser's Back button shows the old page from memory: clear the loader
  window.addEventListener('pageshow', App.loaded);
});

/* ---------- admin-managed lists (student categories, waiver reasons, notice categories) ----------
   App.listManager({ kind, title, select, valueBy: 'id' | 'name', onChange }) opens a dialog to add, rename, order and remove items.
   When a <select> is given its options are rebuilt after every change and the current choice is kept. */
(function () {
  const URL = '/Admin/Settings';
  const token = () => $('input[name="__RequestVerificationToken"]').first().val() || '';
  let $m, modal, opt, changed = false;

  function fillSelect(items) {
    if (!opt.select) return;
    const $s = $(opt.select), cur = $s.val(), byId = opt.valueBy === 'id';
    const keep = $s.find('option').filter((_, o) => o.value === '');
    $s.empty().append(keep);
    items.forEach(i => $s.append(new Option(i.name, byId ? i.id : i.name)));
    if (cur && $s.find('option').filter((_, o) => o.value === cur).length) $s.val(cur);
    else if (!keep.length && items.length) $s.val(byId ? String(items[0].id) : items[0].name);
    $s.trigger('change');
  }

  function render(items) {
    const n = items.length;
    $m.find('.lm-list').html(items.map((i, k) => `
      <li class="lm-item d-flex align-items-center gap-2" data-id="${i.id}">
        <div class="btn-group btn-group-sm">
          <button type="button" class="btn btn-light btn-xs lm-move" data-dir="-1" ${k === 0 ? 'disabled' : ''} aria-label="Move ${App.esc(i.name)} up"><i class="bi bi-arrow-up"></i></button>
          <button type="button" class="btn btn-light btn-xs lm-move" data-dir="1" ${k === n - 1 ? 'disabled' : ''} aria-label="Move ${App.esc(i.name)} down"><i class="bi bi-arrow-down"></i></button>
        </div>
        <span class="lm-name flex-grow-1 fw-semi text-truncate">${App.esc(i.name)}</span>
        ${i.system ? `<span class="badge bs-secondary" title="${opt.kind === 'StudentCategory' ? 'The first category is the default' : 'Used by the system'}">${opt.kind === 'StudentCategory' ? 'Default' : 'Built-in'}</span>` : ''}
        ${i.used ? `<span class="small text-muted text-nowrap">${i.used} ${opt.usedLabel || 'used'}</span>` : ''}
        ${i.locked ? '' : `<button type="button" class="btn btn-light btn-xs lm-ren" aria-label="Rename ${App.esc(i.name)}"><i class="bi bi-pencil"></i></button>`}
        ${i.system ? '' : `<button type="button" class="btn btn-light btn-xs lm-del" aria-label="Remove ${App.esc(i.name)}"><i class="bi bi-trash text-danger"></i></button>`}
      </li>`).join('') || '<li class="text-muted small p-2">Nothing yet – add the first one above.</li>');
    $m.data('items', items);
  }

  function post(handler, data) {
    $m.find('.lm-busy').removeClass('d-none');
    return $.post(`${URL}?handler=${handler}`, Object.assign({ __RequestVerificationToken: token(), kind: opt.kind }, data))
      .done(r => {
        render(r.items); fillSelect(r.items);
        if (r.ok) { changed = true; if (opt.onChange) opt.onChange(r.items); App.toast(r.msg); } else App.toast(r.msg, 'error');
      })
      .fail(() => App.toast('Could not save – please try again', 'error'))
      .always(() => $m.find('.lm-busy').addClass('d-none'));
  }

  function build() {
    $m = $(`<div class="modal fade" tabindex="-1" aria-labelledby="lmTitle"><div class="modal-dialog modal-dialog-scrollable"><div class="modal-content">
      <div class="modal-header"><h5 class="modal-title" id="lmTitle"></h5><span class="spinner-border spinner-border-sm text-primary ms-2 lm-busy d-none" role="status"></span><button type="button" class="btn-close" data-bs-dismiss="modal" aria-label="Close"></button></div>
      <div class="modal-body">
        <form class="d-flex gap-2 mb-3 lm-add" novalidate data-no-loader><input class="form-control" name="name" required aria-label="New item name"><button class="btn btn-primary text-nowrap"><i class="bi bi-plus-lg me-1"></i>Add</button></form>
        <ul class="list-unstyled mb-2 lm-list"></ul>
        <div class="small text-muted lm-note"></div>
      </div>
      <div class="modal-footer"><button type="button" class="btn btn-light" data-bs-dismiss="modal">Done</button></div></div></div></div>`).appendTo('body');
    modal = new bootstrap.Modal($m[0]);
    /* opened from inside another dialog (e.g. Add Staff): lift it above, and pause that dialog's focus trap so typing works */
    let under = null;
    $m.on('show.bs.modal', () => {
      const el = $('.modal.show').not($m).last()[0];
      under = el ? bootstrap.Modal.getInstance(el) : null;
      $m.toggleClass('lm-stacked', !!under);
      if (under && under._focustrap) under._focustrap.deactivate();
    });
    $m.on('shown.bs.modal', () => { if (under) $('.modal-backdrop').last().addClass('lm-backdrop'); });
    $m.on('hidden.bs.modal', () => {
      if (under) { if (under._focustrap) under._focustrap.activate(); document.body.classList.add('modal-open'); under = null; }
      if (changed && opt.onClose) opt.onClose();
    });
    $m.on('submit', '.lm-add', function (e) {
      e.preventDefault(); e.stopImmediatePropagation();
      const $i = $(this).find('input'), v = $i.val().trim();
      if (!v) { $i.trigger('focus'); return App.toast('Enter a name', 'error'); }
      post('ItemSave', { name: v }).done(r => { if (r.ok) $i.val('').trigger('focus'); });
    });
    $m.on('click', '.lm-move', function () { post('ItemMove', { id: $(this).closest('li').data('id'), dir: this.dataset.dir }); });
    $m.on('click', '.lm-ren', function () {
      const id = $(this).closest('li').data('id'), it = $m.data('items').find(x => x.id === id);
      Swal.fire({ title: 'Rename', input: 'text', inputValue: it.name, inputAttributes: { maxlength: opt.max, 'aria-label': 'New name' }, showCancelButton: true,
        confirmButtonText: 'Save', confirmButtonColor: '#1E3A8A', inputValidator: v => !v.trim() && 'Enter a name' })
        .then(r => { if (r.isConfirmed && r.value.trim() !== it.name) post('ItemSave', { id, name: r.value.trim() }); });
    });
    $m.on('click', '.lm-del', function () {
      const id = $(this).closest('li').data('id'), it = $m.data('items').find(x => x.id === id);
      Swal.fire({ title: `Remove “${it.name}”?`, text: opt.deleteNote || '', icon: 'warning', showCancelButton: true, confirmButtonText: 'Remove', confirmButtonColor: '#DC2626' })
        .then(r => { if (r.isConfirmed) post('ItemDelete', { id }); });
    });
  }

  App.listManager = function (o) {
    opt = Object.assign({ valueBy: 'name', max: 60 }, o); changed = false;
    if (!$m) build();
    $m.find('.modal-title').text(opt.title || 'Manage list');
    $m.find('.lm-add input').attr({ maxlength: opt.max, placeholder: opt.placeholder || 'Type a new name and press Add' }).val('');
    $m.find('.lm-note').html(opt.note || '');
    $m.find('.lm-list').html('<li class="text-muted small p-2"><span class="spinner-border spinner-border-sm me-2"></span>Loading…</li>');
    modal.show();
    $.getJSON(URL, { handler: 'Items', kind: opt.kind }).done(r => render(r.items)).fail(() => App.toast('Could not load the list', 'error'));
  };

  /* <button data-list-manager="WaiverReason" data-list-select="#wReason" data-list-title="..."> */
  $(document).on('click', '[data-list-manager]', function (e) {
    e.preventDefault();
    const d = this.dataset;
    App.listManager({ kind: d.listManager, title: d.listTitle, select: d.listSelect, valueBy: d.listValue || 'name', max: +d.listMax || 60,
      placeholder: d.listPlaceholder, note: d.listNote, usedLabel: d.listUsed, deleteNote: d.listDelete,
      onClose: d.listReload !== undefined ? () => { App.loading(); location.reload(); } : null });
  });
})();

/* ---------- apply-for-leave form: live day count and balance (<form data-leave-form data-preview="url">) ---------- */
$(function () {
  $('form[data-leave-form]').each(function () {
    const f = this, $p = $(f).find('#lfPrev'); let req = 0, ok = false;
    const val = id => $(f).find(id).val();
    function preview() {
      const staffId = val('#lfStaff'), typeId = val('#lfType'), from = val('#lfFrom'), to = val('#lfTo');
      if (from && (!to || to < from)) $(f).find('#lfTo').val(from);
      const t = val('#lfTo');
      ok = false;
      if (!staffId || !typeId || !from || !t) { $p.attr('class', 'leave-preview').html('<i class="bi bi-info-circle me-1"></i>Choose ' + (!staffId ? 'the staff member, ' : '') + 'the leave type and dates to see the days and balance.'); return; }
      const n = ++req;
      $p.attr('class', 'leave-preview').html('<span class="spinner-border spinner-border-sm me-2"></span>Checking…');
      $.getJSON(f.dataset.preview, { staffId, typeId, from, to: t }).done(r => {
        if (n !== req) return;
        const left = r.quota > 0 ? r.quota - r.used - r.pending : null;
        let cls = 'ok', msg = `<b>${r.days}</b> school day${r.days === 1 ? '' : 's'} (weekends &amp; holidays not counted)`;
        if (r.quota > 0) msg += ` · balance <b>${left}</b> of ${r.quota}${r.pending ? ` <span class="text-muted">(${r.pending} waiting)</span>` : ''}`;
        else msg += ' · no yearly limit';
        if (r.days === 0) { cls = 'bad'; msg = 'There is no school day in this range (weekend or holiday).'; }
        else if (r.overlap) { cls = 'bad'; msg = 'Another leave already covers these dates: ' + App.esc(r.overlap); }
        else if (left !== null && r.days > left) { cls = 'bad'; msg += `<div>This request needs ${r.days} day${r.days === 1 ? '' : 's'} – not enough balance.</div>`; }
        else ok = true;
        $p.attr('class', 'leave-preview ' + cls).html(`<i class="bi ${cls === 'ok' ? 'bi-check-circle' : 'bi-exclamation-triangle'} me-1"></i>${msg}`);
      }).fail(() => { if (n === req) $p.attr('class', 'leave-preview bad').text('Could not check the balance.'); });
    }
    $(f).on('change', '#lfStaff, #lfType, #lfFrom, #lfTo', preview);
    $(f).on('submit', e => {
      f.classList.add('was-validated');
      if (!f.checkValidity()) { e.preventDefault(); return App.toast('Fill in the required fields', 'error'); }
      if (!ok) { e.preventDefault(); App.toast($p.text().trim() || 'Check the dates', 'error'); }
    });
    f.reset && $(f).closest('.modal').on('show.bs.modal', () => { f.reset(); f.classList.remove('was-validated'); $(f).find('[data-staff-pick]').val('').trigger('change'); preview(); });
  });
});
