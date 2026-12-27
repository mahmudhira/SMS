using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin.Reports;

[Authorize(Roles = Roles.Office)]
public class PromotionModel(Db db) : AppPage(db)
{
    [BindProperty(SupportsGet = true)] public int? Year { get; set; }
    public List<PromotionReportRow> Rows { get; set; } = [];
    public async Task OnGetAsync()
    {
        Year ??= School.CurrentYear;
        Rows = await Db.List<PromotionReportRow>("dbo.usp_Report_Promotion", new { Year });
    }
}
