using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin;

/// <summary>Cash Counter (template collection.html): find a student, month × fee-head due matrix, payment panel with waiver,
/// late fine, amount received (partial payment / change) and channel, and today's collections.</summary>
[Authorize(Roles = Roles.Fees)]
public class CollectionModel(Db db) : AppPage(db)
{
    /// <summary>Waiver reasons, set by the admin in Settings.</summary>
    public List<string> WaiveReasons { get; set; } = [];
    public static readonly (string Id, string Icon, string Color)[] Channels =
        [("Cash", "bi-cash-coin", "#16A34A"), ("Bank", "bi-bank", "#1E3A8A"), ("bKash", "bi-phone", "#E2136E"), ("Nagad", "bi-phone-vibrate", "#F26722"), ("Card", "bi-credit-card-2-front", "#7C3AED")];

    [BindProperty(SupportsGet = true)] public string? Id { get; set; }
    [BindProperty(SupportsGet = true)] public string? Rcpt { get; set; }
    public SmsWeb.Data.Student? S { get; set; }
    public LedgerSummary Sum { get; set; } = new();
    public List<LedgerLine> Lines { get; set; } = [];
    public List<FeeHead> Heads { get; set; } = [];
    public List<ReceiptHeader> History { get; set; } = [];
    public List<TodayRow> Today { get; set; } = [];
    public List<SmsWeb.Pages.Admin.Students.EditModel.PickRow> Pick { get; set; } = [];
    public ReceiptHeader? Saved { get; set; }

    /// <summary>One row of the matrix: a charge month.</summary>
    public record Row(int Year, int Month, List<LedgerLine> Items, bool Upcoming, bool Arrear, bool Overdue)
    {
        public decimal Due => Items.Sum(i => i.Balance);
        public bool Paid => Due <= 0;
        public string Status => Paid ? "Paid" : Items.Any(i => i.Paid > 0) ? "Partial" : Upcoming ? "Upcoming" : "Due";
    }
    public List<Row> Rows { get; set; } = [];
    public List<FeeHead> Cols { get; set; } = [];

    public bool IsOverdue(LedgerLine l)
    {
        if (l.IsPaid || !l.IsDue) return false;
        var t = DateTime.Today; var curYm = School.CurrentYear * 12 + (t.Year > School.CurrentYear ? 12 : t.Month);
        var dd = Heads.FirstOrDefault(h => h.FeeHeadId == l.FeeHeadId)?.DueDay ?? 0;
        return l.FeeYear * 12 + (l.FeeMonth ?? 1) < curYm || (dd > 0 && t.Day > dd);
    }
    public decimal LateFine(LedgerLine l) => Heads.FirstOrDefault(h => h.FeeHeadId == l.FeeHeadId)?.LateFine ?? 0;
    public decimal Arrear => Rows.Where(r => r.Arrear).Sum(r => r.Due);

    /// <summary>Top bar quick search: students whose ID, name, phone or father's name match (active ones first).</summary>
    public async Task<IActionResult> OnGetFindAsync(string? q)
    {
        q = (q ?? "").Trim();
        if (q.Length == 0) return new JsonResult(Array.Empty<object>());
        var all = await Db.List<SmsWeb.Pages.Admin.Students.EditModel.PickRow>("dbo.usp_Student_Pick");
        bool Has(string? v) => v != null && v.Contains(q, StringComparison.OrdinalIgnoreCase);
        var hits = all.Where(s => Has(s.StudentId) || Has(s.Name) || Has(s.Phone))
            .OrderBy(s => s.Status == "Active" ? 0 : 1)
            .ThenBy(s => s.StudentId.Equals(q, StringComparison.OrdinalIgnoreCase) ? 0 : s.StudentId.StartsWith(q, StringComparison.OrdinalIgnoreCase) || s.Name.StartsWith(q, StringComparison.OrdinalIgnoreCase) ? 1 : 2)
            .Take(8)
            .Select(s => new { id = s.StudentId, name = s.Name, cls = $"{s.ClassName} – {s.Section}", roll = s.Roll, phone = s.Phone, status = s.Status, shift = MultiShift ? s.ShiftName : null });
        return new JsonResult(hits);
    }

    public async Task<IActionResult> OnGetAsync()
    {
        Heads = await Db.List<FeeHead>("dbo.usp_FeeHead_List");
        WaiveReasons = await LookupNames(LookupItem.WaiverReason);
        Today = await Db.List<TodayRow>("dbo.usp_Collection_Today");
        Pick = await Db.List<SmsWeb.Pages.Admin.Students.EditModel.PickRow>("dbo.usp_Student_Pick");
        if (!string.IsNullOrEmpty(Rcpt)) Saved = await Db.One<ReceiptHeader>("dbo.usp_Receipt_Get", new { ReceiptNo = Rcpt });
        if (string.IsNullOrWhiteSpace(Id)) return Page();
        Id = Id.Trim();
        S = await Db.One<SmsWeb.Data.Student>("dbo.usp_Student_Get", new { StudentId = Id });
        if (S == null)
        {
            // not an exact Student ID (a name, phone or part of an ID): show the matching students instead
            if (Menu.Allows(HttpContext.Items[Menu.AccessKey] as ISet<string>, "/Admin/Students", null))
                return Redirect("/Admin/Students?Status=All&Q=" + Uri.EscapeDataString(Id));
            Flash("No student found with ID " + Id, "error");
            return Page();
        }
        (Sum, Lines) = await Db.Multi("dbo.usp_Student_Ledger", new { S.StudentId }, async g => (await g.ReadFirstAsync<LedgerSummary>(), (await g.ReadAsync<LedgerLine>()).ToList()));
        History = await Db.List<ReceiptHeader>("dbo.usp_Receipt_ListByStudent", new { S.StudentId });

        // this session's months (paid ones too) + unpaid months of earlier sessions + later months for advance payment
        var shown = Lines.Where(l => l.FeeYear >= S.SessionYear || !l.IsPaid).ToList();
        var order = Heads.Select((h, i) => (h.FeeHeadId, i)).ToDictionary(x => x.FeeHeadId, x => x.i);
        Cols = shown.Select(l => l.FeeHeadId).Distinct().OrderBy(id => order.GetValueOrDefault(id, 99)).Select(id => Heads.First(h => h.FeeHeadId == id)).ToList();
        Rows = shown.GroupBy(l => (l.FeeYear, M: l.FeeMonth ?? 1)).OrderBy(g => g.Key.FeeYear).ThenBy(g => g.Key.M)
            .Select(g => new Row(g.Key.FeeYear, g.Key.M, g.ToList(), g.All(i => !i.IsDue), g.Key.FeeYear < S.SessionYear, g.Any(IsOverdue))).ToList();
        return Page();
    }

    public async Task<IActionResult> OnPostAsync(string id, int[] feeIds, decimal waiver, string? waiverReason, string? waiverNote, decimal fine,
        decimal? received, string? channel, string? reference, string? remarks)
    {
        if (feeIds.Length == 0) { Flash("Select at least one month to collect", "error"); return Redirect($"/Admin/Collection?id={id}"); }
        if (waiver > 0 && waiverReason == "Other" && string.IsNullOrWhiteSpace(waiverNote)) { Flash("Write the waiver details", "error"); return Redirect($"/Admin/Collection?id={id}"); }
        var reason = waiver > 0 ? (string.IsNullOrWhiteSpace(waiverNote) ? waiverReason : $"{waiverReason} – {waiverNote.Trim()}") : null;
        if (reason is { Length: > 250 }) reason = reason[..250];
        string? no = null;
        var ok = await Try(async () => no = await Db.One<string>("dbo.usp_Collection_Save", new
        {
            StudentId = id, FeeIds = Db.IdList(feeIds), Waiver = Math.Floor(waiver), WaiverReason = reason, Fine = Math.Round(fine), Received = received,
            Channel = Channels.Any(c => c.Id == channel) ? channel : "Cash", Reference = reference?.Trim(), Remarks = remarks?.Trim(), CreatedBy = UserName
        }));
        return Redirect(ok ? $"/Admin/Collection?id={id}&rcpt={no}" : $"/Admin/Collection?id={id}");
    }

    public class TodayRow
    {
        public string ReceiptNo { get; set; } = "";
        public string StudentId { get; set; } = "";
        public string StudentName { get; set; } = "";
        public DateTime ReceiptDate { get; set; }
        public string Channel { get; set; } = "";
        public decimal Total { get; set; }
        public decimal Waiver { get; set; }
        public bool IsVoid { get; set; }
    }
}
