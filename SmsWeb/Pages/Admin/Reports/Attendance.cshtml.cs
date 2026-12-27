using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin.Reports;

[Authorize(Roles = Roles.Office)]
public class AttendanceModel(Db db) : AppPage(db)
{
    [BindProperty(SupportsGet = true)] public string Kind { get; set; } = "student";
    [BindProperty(SupportsGet = true)] public DateTime? From { get; set; }
    [BindProperty(SupportsGet = true)] public DateTime? To { get; set; }
    [BindProperty(SupportsGet = true)] public int? ClassId { get; set; }
    [BindProperty(SupportsGet = true)] public string? Section { get; set; }
    public List<AttSummaryRow> Rows { get; set; } = [];
    public bool Staff => Kind == "staff";

    public async Task OnGetAsync()
    {
        From ??= new DateTime(DateTime.Today.Year, DateTime.Today.Month, 1);
        To ??= DateTime.Today;
        Rows = Staff
            ? await Db.List<AttSummaryRow>("dbo.usp_Report_StaffAtt", new { From, To })
            : await Db.List<AttSummaryRow>("dbo.usp_Report_StudentAtt", new { ClassId, Section = string.IsNullOrEmpty(Section) ? null : Section, From, To });
    }
}
