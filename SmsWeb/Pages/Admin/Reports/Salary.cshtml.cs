using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin.Reports;

[Authorize(Roles = Roles.Fees)]
public class SalaryModel(Db db) : AppPage(db)
{
    [BindProperty(SupportsGet = true)] public int? Year { get; set; }
    public List<SalaryReportRow> Rows { get; set; } = [];
    public async Task OnGetAsync()
    {
        Year ??= School.CurrentYear;
        Rows = await Db.List<SalaryReportRow>("dbo.usp_Report_Salary", new { Year });
    }
}
