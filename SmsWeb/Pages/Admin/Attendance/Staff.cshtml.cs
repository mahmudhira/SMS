using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin.Attendance;

[Authorize(Roles = Roles.Office)]
public class StaffModel(Db db) : AppPage(db)
{
    [BindProperty(SupportsGet = true)] public DateTime? Date { get; set; }
    public AttSheetHeader Head { get; set; } = new();
    public List<StaffAttRow> Rows { get; set; } = [];

    public async Task OnGetAsync()
    {
        Date ??= DateTime.Today;
        if (Date > DateTime.Today) Date = DateTime.Today;
        (Head, Rows) = await Db.Multi("dbo.usp_StaffAtt_Sheet", new { AttDate = Date }, async g => (await g.ReadFirstAsync<AttSheetHeader>(), (await g.ReadAsync<StaffAttRow>()).ToList()));
    }

    public async Task<IActionResult> OnPostAsync()
    {
        Date ??= DateTime.Today;
        var rows = Request.Form.Keys.Where(k => k.StartsWith("a-")).Select(k =>
        {
            var id = k[2..];
            TimeSpan? t = TimeSpan.TryParse(Request.Form["t-" + id], out var ts) ? ts : null;
            return (id, Request.Form[k].ToString(), t);
        }).Where(r => r.Item2.Length == 1).ToList();
        await Try(() => Db.Exec("dbo.usp_StaffAtt_Save", new { AttDate = Date, Rows = Data.Db.AttList(rows), By = UserName }), $"Staff attendance saved for {Fmt.Date(Date)}");
        return Redirect($"/Admin/Attendance/Staff?date={Date:yyyy-MM-dd}");
    }
}
