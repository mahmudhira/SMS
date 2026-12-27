using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin.Reports;

[Authorize(Roles = Roles.Fees)]
public class IncomeExpenseModel(Db db) : AppPage(db)
{
    [BindProperty(SupportsGet = true)] public int? Year { get; set; }
    public List<IncomeExpenseMonth> Months { get; set; } = [];
    public List<CategoryAmount> Categories { get; set; } = [];
    public async Task OnGetAsync()
    {
        Year ??= School.CurrentYear;
        (Months, Categories) = await Db.Multi("dbo.usp_Report_IncomeExpense", new { Year }, async g => ((await g.ReadAsync<IncomeExpenseMonth>()).ToList(), (await g.ReadAsync<CategoryAmount>()).ToList()));
    }
}
