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
