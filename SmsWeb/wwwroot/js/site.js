/* Olympious SMS – shared client helpers (server-rendered pages) */
window.App = (function () {
  const App = {};
  App.toast = (title, icon = 'success') => Swal.fire({ toast: true, position: 'top-end', icon, title, showConfirmButton: false, timer: 2600, timerProgressBar: true });
  App.money = n => '৳ ' + Math.round(Number(n) || 0).toLocaleString('en-IN');
  App.esc = s => String(s ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  App.dt = (sel, opts) => $(sel).DataTable($.extend(true, {
    pageLength: 25, lengthMenu: [10, 25, 50, 100], autoWidth: false,
    language: { search: '', searchPlaceholder: 'Search…', emptyTable: 'No records found', zeroRecords: 'No matching records' }
  }, opts || {}));
  /** Export an HTML table (skips .no-export columns) to Excel. */
  App.exportTable = (sel, file, title) => {
    const $t = $(sel), dt = $.fn.dataTable.isDataTable(sel) ? $(sel).DataTable() : null;
    const keep = $t.find('thead th').map((i, th) => $(th).hasClass('no-export') ? null : i).get();
    const txt = el => $(el).text().replace(/\s+/g, ' ').trim();
    const num = t => { const n = t.replace(/[৳,\s]/g, ''); return /^-?\d+(\.\d+)?$/.test(n) && /৳/.test(t) ? +n : t; };
    const aoa = [];
    if (title) aoa.push([title], []);
    aoa.push(keep.map(i => txt($t.find('thead th').eq(i))));
    const rows = dt ? dt.rows({ search: 'applied', order: 'applied' }).nodes().toArray() : $t.find('tbody tr').toArray();
    rows.forEach(tr => { const td = $(tr).children('td'); if (td.length > 1) aoa.push(keep.map(i => num(txt(td.eq(i))))); });
    const ws = XLSX.utils.aoa_to_sheet(aoa), wb = XLSX.utils.book_new();
    XLSX.utils.book_append_sheet(wb, ws, 'Sheet1'); XLSX.writeFile(wb, file || 'export.xlsx');
    App.toast('Excel exported');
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
    const o = $(this).data('order');
    App.dt(this, { order: o ? JSON.parse(String(o).replace(/'/g, '"')) : [], paging: $(this).data('paging') !== false, columnDefs: [{ targets: 'no-sort', orderable: false }] });
  });
  $(document).on('click', '[data-export]', function () { App.exportTable($(this).data('export'), $(this).data('file'), $(this).data('title')); });
  $(document).on('click', '[data-print]', () => window.print());

  // confirm before submitting: <form data-confirm="Are you sure?">  /  <button data-confirm="...">
  $(document).on('submit', 'form[data-confirm]', function (e) {
    if (this.dataset.ok) return;
    e.preventDefault();
    const f = this;
    Swal.fire({ title: f.dataset.confirm, text: f.dataset.confirmText || '', icon: f.dataset.icon || 'question', showCancelButton: true, confirmButtonText: f.dataset.confirmBtn || 'Yes, continue', confirmButtonColor: '#1E3A8A' })
      .then(r => { if (r.isConfirmed) { f.dataset.ok = '1'; f.submit(); } });
  });
  // auto-submit selects: <select data-autosubmit>
  $(document).on('change', '[data-autosubmit]', function () { this.form.submit(); });
});
