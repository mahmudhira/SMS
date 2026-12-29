using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin.Salary;

[Authorize(Roles = Roles.Fees)]
public class IndexModel(Db db) : AppPage(db)
{
    /// <summary>Month as yyyy-MM; defaults to last month (salary is paid in the following month).</summary>
    [BindProperty(SupportsGet = true)] public string? Month { get; set; }
    [BindProperty(SupportsGet = true)] public string? Designation { get; set; }
    public int Year { get; set; }
    public int Mo { get; set; }
    public List<SalaryMonthRow> Rows { get; set; } = [];
    public List<string> Designations { get; set; } = [];
    public List<(string Key, string Label)> Months { get; set; } = [];

    void Parse()
    {
        var last = DateTime.Today.AddMonths(-1);
        if (Month is { Length: 7 } && DateTime.TryParse(Month + "-01", out var d)) { Year = d.Year; Mo = d.Month; }
        else { Year = last.Year; Mo = last.Month; }
        Month = $"{Year}-{Mo:00}";
        for (var m = DateTime.Today; m >= new DateTime(School.CurrentYear, 1, 1); m = m.AddMonths(-1)) Months.Add(($"{m:yyyy-MM}", $"{Fmt.Month(m.Month)} {m.Year}"));
    }

    public async Task OnGetAsync()
    {
        Parse();
        Designations = await LookupNames(LookupItem.Designation);
        Rows = await Db.List<SalaryMonthRow>("dbo.usp_Salary_Month", new { Year, Month = Mo, Designation = string.IsNullOrEmpty(Designation) ? null : Designation });
    }

    public async Task<IActionResult> OnPostPayAsync(string[] staffId, decimal[] bonus, decimal[] deduction, string?[] note, DateTime payDate, string channel, string? voucher)
    {
        Parse();
        var rows = staffId.Select((id, i) => (id, i < bonus.Length ? bonus[i] : 0, i < deduction.Length ? deduction[i] : 0, i < note.Length ? note[i] : null)).ToList();
        SalaryPayResult? r = null;
        if (await Try(async () => r = await Db.One<SalaryPayResult>("dbo.usp_Salary_Pay", new { Year, Month = Mo, PayDate = payDate, Channel = channel, Voucher = voucher, By = UserName, Rows = Data.Db.SalaryList(rows) })) && r != null)
            Flash($"Salary paid · {r.Paid} staff · {Fmt.Money(r.Total)} · posted to Expenditure ({r.FirstExpense}{(r.Paid > 1 ? " … " + r.LastExpense : "")})");
        return Redirect($"/Admin/Salary?month={Month}");
    }

    public async Task<IActionResult> OnPostUnpayAsync(int id, string reason, string? note)
    {
        if (!IsAdmin) return Forbid(Auth.Staff);
        Parse();
        await Try(() => Db.Exec("dbo.usp_Salary_Unpay", new { SalaryPaymentId = id, Reason = string.IsNullOrWhiteSpace(note) ? reason : $"{reason} - {note}", By = UserName }), "Salary reversed · the month shows unpaid again");
        return Redirect($"/Admin/Salary?month={Month}");
    }
}
