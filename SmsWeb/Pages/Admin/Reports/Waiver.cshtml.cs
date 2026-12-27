using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin.Reports;

[Authorize(Roles = Roles.Fees)]
public class WaiverModel(Db db) : AppPage(db)
{
    [BindProperty(SupportsGet = true)] public DateTime? From { get; set; }
    [BindProperty(SupportsGet = true)] public DateTime? To { get; set; }
    public List<WaiverRow> Rows { get; set; } = [];
    public async Task OnGetAsync()
    {
        From ??= new DateTime(School.CurrentYear, 1, 1); To ??= DateTime.Today;
        Rows = await Db.List<WaiverRow>("dbo.usp_Report_Waiver", new { From, To });
    }
}
