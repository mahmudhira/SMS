using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin.Reports;

[Authorize(Roles = Roles.Fees)]
public class DueModel(Db db) : AppPage(db)
{
    [BindProperty(SupportsGet = true)] public int? ClassId { get; set; }
    [BindProperty(SupportsGet = true)] public string? Section { get; set; }
    public List<DueRow> Rows { get; set; } = [];
    public async Task OnGetAsync() => Rows = await Db.List<DueRow>("dbo.usp_Report_Due", new { ClassId, Section = string.IsNullOrEmpty(Section) ? null : Section });
}
