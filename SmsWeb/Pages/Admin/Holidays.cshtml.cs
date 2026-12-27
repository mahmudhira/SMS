using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin;

/// <summary>Holiday calendar: every staff member can see it, the office can edit it.</summary>
[Authorize(Roles = Roles.AllStaff)]
public class HolidaysModel(Db db) : AppPage(db)
{
    [BindProperty(SupportsGet = true)] public int? Y { get; set; }
    [BindProperty(SupportsGet = true)] public int? M { get; set; }
    public List<Holiday> List { get; set; } = [];
    public bool CanEdit => User.IsInRole(Roles.Admin) || User.IsInRole(Roles.Manager);
    public static readonly string[] Types = ["Govt. holiday", "Religious", "School vacation", "Exam break", "Other"];

    public async Task OnGetAsync()
    {
        Y ??= DateTime.Today.Year; M ??= DateTime.Today.Month;
        if (M < 1) { M = 12; Y--; } else if (M > 12) { M = 1; Y++; }
        List = await Db.List<Holiday>("dbo.usp_Holiday_List", new { Year = Y });
    }

    public async Task<IActionResult> OnPostSaveAsync(DateTime from, DateTime? to, string title, string type, DateTime? oldDate)
    {
        if (!CanEdit) return Forbid(Auth.Staff);
        int days = 0;
        if (await Try(async () => days = await Db.One<int>("dbo.usp_Holiday_Save", new { From = from, To = to, Title = title, HolidayType = type, OldDate = oldDate, By = UserName })))
            Flash($"{title} · {days} day{(days == 1 ? "" : "s")} saved");
        return Redirect($"/Admin/Holidays?y={from.Year}&m={from.Month}");
    }

    public async Task<IActionResult> OnPostDeleteAsync(DateTime from, DateTime? to, string? title)
    {
        if (!CanEdit) return Forbid(Auth.Staff);
        await Try(() => Db.Exec("dbo.usp_Holiday_Delete", new { From = from, To = to, Title = title }), "Holiday removed – those days are school days again");
        return Redirect($"/Admin/Holidays?y={from.Year}&m={from.Month}");
    }
}
