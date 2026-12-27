using System.Text.Json;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin.Fees;

/// <summary>Add adhoc charges (fine, lost book, picnic …) for many students at once from an Excel / CSV sheet.</summary>
[Authorize(Roles = Roles.Office)]
public class AdhocUploadModel(Db db) : AppPage(db)
{
    public record Line(int Row, bool Ok, string StudentId, string Head, decimal Amount, string Message);
    public List<FeeHead> Heads { get; set; } = [];
    public List<Line> Results { get; set; } = [];

    public async Task OnGetAsync() => Heads = (await Db.List<FeeHead>("dbo.usp_FeeHead_List")).Where(h => h.FeeType == "Adhoc" && h.IsActive).ToList();

    public async Task<IActionResult> OnPostAsync(string rows, int? defaultHeadId, int? month)
    {
        await OnGetAsync();
        var list = JsonSerializer.Deserialize<List<Dictionary<string, string?>>>(rows) ?? [];
        var n = 0;
        foreach (var r in list)
        {
            n++;
            string? V(string k) => r.TryGetValue(k, out var v) && !string.IsNullOrWhiteSpace(v) ? v.Trim() : null;
            var rowNo = int.TryParse(V("_row"), out var rn) ? rn : n + 1;
            var sid = V("id") ?? "";
            var head = Heads.FirstOrDefault(h => string.Equals(h.Name, V("head"), StringComparison.OrdinalIgnoreCase)) ?? (V("head") == null ? Heads.FirstOrDefault(h => h.FeeHeadId == defaultHeadId) : null);
            var amtOk = decimal.TryParse((V("amount") ?? "").Replace(",", ""), out var amt) && amt > 0 && amt == Math.Round(amt);
            int? mo = int.TryParse(V("month"), out var m) && m is >= 1 and <= 12 ? m : Array.FindIndex(Fmt.Months, x => string.Equals(x, V("month")?[..Math.Min(3, V("month")!.Length)], StringComparison.OrdinalIgnoreCase)) is var i and >= 0 ? i + 1 : month;
            var err = new List<string>();
            if (sid.Length == 0) err.Add("Student ID missing");
            if (head == null) err.Add("unknown adhoc fee head");
            if (!amtOk) err.Add("amount must be a whole number above 0");
            if (err.Count > 0) { Results.Add(new(rowNo, false, sid, head?.Name ?? V("head") ?? "", amtOk ? amt : 0, string.Join("; ", err))); continue; }
            try
            {
                await Db.Exec("dbo.usp_Fee_AddAdhoc", new { StudentId = sid, FeeHeadId = head!.FeeHeadId, Amount = amt, FeeMonth = mo, Particulars = V("particulars") });
                Results.Add(new(rowNo, true, sid, head.Name, amt, (V("particulars") ?? "") + (mo != null ? $" · {Fmt.Month(mo.Value)}" : "")));
            }
            catch (Exception ex) when (Data.Db.UserMessage(ex) is { } msg) { Results.Add(new(rowNo, false, sid, head!.Name, amt, msg)); }
        }
        var ok = Results.Count(x => x.Ok);
        Flash($"{ok} charge(s) added · {Fmt.Money(Results.Where(x => x.Ok).Sum(x => x.Amount))}{(ok < Results.Count ? $" · {Results.Count - ok} skipped" : "")}", ok == Results.Count ? "success" : "warning");
        return Page();
    }
}
