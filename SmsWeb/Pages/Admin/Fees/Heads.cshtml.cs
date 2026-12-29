using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin.Fees;

/// <summary>Fee Components (template components.html): every fee head, how often it is charged, due day and late fine.</summary>
[Authorize(Roles = Roles.Office)]
public class HeadsModel(Db db) : AppPage(db)
{
    public List<FeeHead> Heads { get; set; } = [];
    public async Task OnGetAsync() => Heads = await Db.List<FeeHead>("dbo.usp_FeeHead_List");

    public async Task<IActionResult> OnPostAsync(int? feeHeadId, string name, string code, string feeType, int[] months, int dueDay, decimal lateFine, bool isActive, string? description)
    {
        if (string.IsNullOrWhiteSpace(name)) { Flash("Enter the component name", "error"); return Redirect("/Admin/Fees/Heads"); }
        if (feeType is not ("OneTime" or "Monthly" or "Periodic" or "Adhoc")) feeType = "Monthly";
        await Try(() => Db.Exec("dbo.usp_FeeHead_Save", new
        {
            FeeHeadId = feeHeadId, Name = name.Trim(), FeeType = feeType, IsActive = isActive, Code = code, Description = description?.Trim(),
            DueDay = (byte)Math.Clamp(feeType == "Adhoc" ? 0 : dueDay, 0, 31), LateFine = feeType is "Monthly" or "Periodic" ? Math.Max(0, Math.Round(lateFine)) : 0,
            Months = Data.Db.MonthList(feeType == "Periodic" ? months : []),
            MonthAmounts = Data.Db.MonthAmountList(feeType == "Periodic" ? months.Select(m => (m, MonthAmount(m))) : [])
        }), feeHeadId == null ? "Component added" : "Component updated");
        return Redirect("/Admin/Fees/Heads");
    }

    /// <summary>Amount typed for a periodic month (blank = set per class in Fee Configuration).</summary>
    decimal? MonthAmount(int m) => decimal.TryParse(Request.Form[$"ma{m}"], System.Globalization.NumberStyles.Number, System.Globalization.CultureInfo.InvariantCulture, out var a) && a > 0 ? Math.Round(a) : null;

    public async Task<IActionResult> OnPostActiveAsync(int feeHeadId, bool isActive)
    {
        await Try(() => Db.Exec("dbo.usp_FeeHead_SetActive", new { FeeHeadId = feeHeadId, IsActive = isActive }), isActive ? "Component activated" : "Component deactivated");
        return Redirect("/Admin/Fees/Heads");
    }

    public async Task<IActionResult> OnPostDeleteAsync(int feeHeadId)
    {
        await Try(() => Db.Exec("dbo.usp_FeeHead_Delete", new { FeeHeadId = feeHeadId }), "Component deleted");
        return Redirect("/Admin/Fees/Heads");
    }
}
