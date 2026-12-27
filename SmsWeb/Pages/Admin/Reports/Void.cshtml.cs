using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin.Reports;

[Authorize(Roles = Roles.Fees)]
public class VoidModel(Db db) : AppPage(db)
{
    [BindProperty(SupportsGet = true)] public DateTime? From { get; set; }
    [BindProperty(SupportsGet = true)] public DateTime? To { get; set; }
    [BindProperty(SupportsGet = true)] public string? Kind { get; set; }
    public List<VoidRow> Rows { get; set; } = [];
    public async Task OnGetAsync()
    {
        From ??= new DateTime(School.CurrentYear, 1, 1); To ??= DateTime.Today;
        Rows = await Db.List<VoidRow>("dbo.usp_Report_Void", new { From, To });
        if (!string.IsNullOrEmpty(Kind)) Rows = Rows.Where(r => r.Kind == Kind).ToList();
    }
}
