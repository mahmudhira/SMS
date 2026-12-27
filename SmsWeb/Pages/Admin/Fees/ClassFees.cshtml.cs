using System.Text.Json;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin.Fees;

/// <summary>Fee Configuration (template fee-config.html): class-wise default, Class + Category, By Category and an effective preview.
/// The whole rule set is edited in the browser and saved in one go.</summary>
[Authorize(Roles = Roles.Office)]
public class ClassFeesModel(Db db) : AppPage(db)
{
    public List<FeeHead> Heads { get; set; } = [];
    public List<StudentCategory> Categories { get; set; } = [];
    public List<FeeRule> Rules { get; set; } = [];
    public List<ClassMonth> ClassMonths { get; set; } = [];

    public async Task OnGetAsync()
    {
        Heads = (await Db.List<FeeHead>("dbo.usp_FeeHead_List")).Where(h => h.FeeType != "Adhoc").ToList();
        Categories = await Db.List<StudentCategory>("dbo.usp_StudentCategory_List");
        Rules = await Db.List<FeeRule>("dbo.usp_FeeRule_List");
        (ClassMonths, _) = await Db.Multi("dbo.usp_PayableMonth_List", null, async g => ((await g.ReadAsync<ClassMonth>()).ToList(), 0));
    }

    public async Task<IActionResult> OnPostAsync(string rulesJson)
    {
        List<FeeRule>? rules;
        try { rules = string.IsNullOrWhiteSpace(rulesJson) ? null : JsonSerializer.Deserialize<List<FeeRule>>(rulesJson, new JsonSerializerOptions { PropertyNameCaseInsensitive = true }); }
        catch (JsonException) { rules = null; }
        if (rules == null) { Flash("Could not read the fee configuration. Reload the page and try again.", "error"); return Redirect("/Admin/Fees/ClassFees"); }
        if (!rules.Any(r => r.Scope == "class" && r.Amount > 0)) { Flash("At least one class-wise default amount is needed. Nothing was saved.", "error"); return Redirect("/Admin/Fees/ClassFees"); }
        foreach (var r in rules) if (r.Amount.HasValue) r.Amount = Math.Round(r.Amount.Value);
        await Try(() => Db.Exec("dbo.usp_FeeRule_SaveAll", new { Rules = Data.Db.FeeRuleList(rules.Where(r => r.Scope is "class" or "category" or "classcat")) }),
            "Fee configuration saved · dues are recalculated with the new amounts");
        return Redirect("/Admin/Fees/ClassFees" + (Request.Form["tab"] is { Count: > 0 } t && !string.IsNullOrEmpty(t[0]) ? "#" + t[0] : ""));
    }
}
