using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin.Fees;

/// <summary>Months in which a class pays its monthly fees (e.g. SSC candidates stop after October). A student can have own months.</summary>
[Authorize(Roles = Roles.Office)]
public class PayableMonthsModel(Db db) : AppPage(db)
{
    [BindProperty(SupportsGet = true)] public int? ClassId { get; set; }
    public Dictionary<int, List<int>> ByClass { get; set; } = [];
    public List<CustomMonthStudent> Custom { get; set; } = [];

    public async Task OnGetAsync()
    {
        ClassId ??= Classes[0].ClassId;
        (var rows, Custom) = await Db.Multi("dbo.usp_PayableMonth_List", null, async g => ((await g.ReadAsync<ClassMonth>()).ToList(), (await g.ReadAsync<CustomMonthStudent>()).ToList()));
        ByClass = Classes.ToDictionary(c => c.ClassId, c => rows.Where(r => r.ClassId == c.ClassId).Select(r => r.FeeMonth).ToList());
    }

    public async Task<IActionResult> OnPostAsync(int[] months, bool applyAll)
    {
        await Try(() => Db.Exec("dbo.usp_PayableMonth_Save", new { ClassId = applyAll ? null : ClassId, Months = Data.Db.MonthList(months) }),
            applyAll ? "Payable months saved for every class" : "Payable months saved · unpaid charges of removed months were dropped");
        return Redirect($"/Admin/Fees/PayableMonths?classId={ClassId}");
    }
}
