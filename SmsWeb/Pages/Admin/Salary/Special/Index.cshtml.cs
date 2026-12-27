using System.Globalization;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin.Salary.Special;

/// <summary>Special payments to staff outside the monthly salary (coaching allowance, overtime, exam script evaluation …).
/// Heads are managed here; each payment is posted to Expenditure (category Staff Allowance).</summary>
[Authorize(Roles = Roles.Fees)]
public class IndexModel(Db db) : AppPage(db)
{
    [BindProperty(SupportsGet = true)] public DateTime? From { get; set; }
    [BindProperty(SupportsGet = true)] public DateTime? To { get; set; }
    [BindProperty(SupportsGet = true)] public int? HeadId { get; set; }
    [BindProperty(SupportsGet = true)] public string? Staff { get; set; }
    [BindProperty(SupportsGet = true)] public int? Paid { get; set; }

    public List<SpecialHead> Heads { get; set; } = [];
    public List<StaffRow> StaffList { get; set; } = [];
    public List<SpecialPayment> Rows { get; set; } = [];
    public SpecialPayResult? Done { get; set; }
    public static readonly string[] Channels = ["Cash", "Bank", "bKash", "Nagad", "Cheque"];

    public async Task OnGetAsync()
    {
        From ??= new DateTime(DateTime.Today.Year, 1, 1);
        To ??= DateTime.Today;
        Heads = await Db.List<SpecialHead>("dbo.usp_SpecialHead_List");
        StaffList = (await Db.List<StaffRow>("dbo.usp_Staff_List")).Where(s => s.Status == "Active").ToList();
        Rows = await Db.List<SpecialPayment>("dbo.usp_Special_List", new { From, To, StaffId = string.IsNullOrEmpty(Staff) ? null : Staff, HeadId });
        if (Paid is { } id && (await Db.One<SpecialPayment>("dbo.usp_Special_Get", new { SpecialPaymentId = id })) is { } p)
            Done = new SpecialPayResult { FirstId = id, FirstVoucher = p.VoucherNo };
    }

    /// <summary>Pays one head to one or more staff (staffId[] / amount[] / remark[] are aligned).</summary>
    public async Task<IActionResult> OnPostPayAsync(int headId, string? forMonth, DateTime payDate, string channel, string? reference,
        string[] staffId, string[] amount, string?[] remark)
    {
        int? fy = null; byte? fm = null;
        if (!string.IsNullOrEmpty(forMonth) && DateTime.TryParseExact(forMonth + "-01", "yyyy-MM-dd", CultureInfo.InvariantCulture, DateTimeStyles.None, out var d)) { fy = d.Year; fm = (byte)d.Month; }
        var rows = new List<(string, decimal, string?)>();
        for (int i = 0; i < staffId.Length; i++)
        {
            if (string.IsNullOrWhiteSpace(staffId[i])) continue;
            if (!decimal.TryParse(i < amount.Length ? amount[i] : "", NumberStyles.Number, CultureInfo.InvariantCulture, out var a) || a <= 0)
            { Flash("Enter an amount above 0 for every staff member", "error"); return Redirect("/Admin/Salary/Special"); }
            rows.Add((staffId[i].Trim(), Math.Round(a, 2), i < remark.Length ? remark[i]?.Trim() : null));
        }
        if (rows.Count == 0) { Flash("Add at least one staff member", "error"); return Redirect("/Admin/Salary/Special"); }
        if (rows.Select(r => r.Item1).Distinct().Count() != rows.Count) { Flash("The same staff member is added twice", "error"); return Redirect("/Admin/Salary/Special"); }
        if (!Channels.Contains(channel)) channel = "Cash";

        SpecialPayResult? r = null;
        var ok = await Try(async () => r = await Db.One<SpecialPayResult>("dbo.usp_Special_Pay", new
        {
            HeadId = headId, ForYear = fy, ForMonth = fm, PayDate = payDate.Date, Channel = channel, Reference = reference?.Trim(), By = UserName,
            Rows = Data.Db.SpecialPayList(rows)
        }));
        if (ok && r != null)
        {
            Flash($"Paid · {r.Paid} staff · {Fmt.Money(r.Total)} · {r.FirstVoucher}{(r.Paid > 1 ? " … " + r.LastVoucher : "")} · posted to Expenditure");
            return Redirect(r.Paid == 1 ? $"/Admin/Salary/Special?paid={r.FirstId}" : "/Admin/Salary/Special");
        }
        return Redirect("/Admin/Salary/Special");
    }

    public async Task<IActionResult> OnPostVoidAsync(int id, string reason, string? note)
    {
        if (!IsAdmin) return Forbid(Auth.Staff);
        await Try(() => Db.Exec("dbo.usp_Special_Void", new { SpecialPaymentId = id, Reason = string.IsNullOrWhiteSpace(note) ? reason : $"{reason} - {note.Trim()}", By = UserName }),
            "Payment voided · its expense entry is voided too");
        return Back();
    }

    /* ---------- heads ---------- */
    public async Task<IActionResult> OnPostHeadAsync(int? headId, string? name, string? description, bool isActive = true)
    {
        await Try(() => Db.Exec("dbo.usp_SpecialHead_Save", new { HeadId = headId, Name = name?.Trim() ?? "", Description = description?.Trim(), IsActive = isActive }),
            headId == null ? $"Head “{name?.Trim()}” added" : "Head updated");
        return Back();
    }

    public async Task<IActionResult> OnPostHeadActiveAsync(int headId)
    {
        var h = (await Db.List<SpecialHead>("dbo.usp_SpecialHead_List")).FirstOrDefault(x => x.HeadId == headId);
        if (h != null)
            await Try(() => Db.Exec("dbo.usp_SpecialHead_Save", new { h.HeadId, h.Name, h.Description, IsActive = !h.IsActive }), $"{h.Name} turned {(h.IsActive ? "off" : "on")}");
        return Back();
    }

    public async Task<IActionResult> OnPostHeadDeleteAsync(int headId)
    {
        await Try(() => Db.Exec("dbo.usp_SpecialHead_Delete", new { HeadId = headId }), "Head deleted");
        return Back();
    }
}
