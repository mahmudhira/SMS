using System.Globalization;
using System.Text.Json;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin.Fees;

/// <summary>Adhoc fee assignment: class-wise Excel wizard, manual entry for one student, and the upload history (batches).</summary>
[Authorize(Roles = Roles.Office)]
public class AdhocUploadModel(Db db) : AppPage(db)
{
    [BindProperty(SupportsGet = true)] public string Tab { get; set; } = "upload";
    [BindProperty(SupportsGet = true)] public string? Sid { get; set; }
    [BindProperty(SupportsGet = true)] public string? Posted { get; set; }

    public List<FeeHead> Heads { get; set; } = [];
    public List<Students.EditModel.PickRow> Pick { get; set; } = [];
    public List<string> Sections => Pick.Select(p => p.Section).Distinct().OrderBy(s => s).ToList();
    public List<AdhocBatch> Batches { get; set; } = [];
    public AdhocBatch? PostedBatch => Posted == null ? null : Batches.FirstOrDefault(b => b.BatchNo == Posted);
    public int CurMonth => DateTime.Today.Month;

    public static readonly string[] Particulars = ["ID card replacement", "Lost library book", "Science lab breakage", "Diary / syllabus", "Sports kit", "Study tour", "Certificate / testimonial"];

    async Task<List<FeeHead>> AdhocHeads() => (await Db.List<FeeHead>("dbo.usp_FeeHead_List")).Where(h => h.FeeType == "Adhoc" && h.IsActive).ToList();

    public async Task OnGetAsync()
    {
        if (Tab is not ("upload" or "manual" or "hist")) Tab = "upload";
        Heads = await AdhocHeads();
        Pick = await Db.List<Students.EditModel.PickRow>("dbo.usp_Student_Pick");
        Batches = await Db.List<AdhocBatch>("dbo.usp_Adhoc_Batches");
    }

    public class WizLine { public string Sid { get; set; } = ""; public string Amount { get; set; } = ""; public string? Part { get; set; } }

    /// <summary>Wizard step 4: posts the valid rows. Every row is checked again here.</summary>
    public async Task<IActionResult> OnPostWizardAsync(int headId, int classId, string? section, int month, string? remarks, string? particulars, string? fileName, string lines)
    {
        var heads = await AdhocHeads();
        var head = heads.FirstOrDefault(h => h.FeeHeadId == headId);
        var cls = Classes.FirstOrDefault(c => c.ClassId == classId);
        if (head == null || cls == null || month is < 1 or > 12) { Flash("Choose the component, class and month", "error"); return Redirect("/Admin/Fees/AdhocUpload"); }
        var other = head.Code == "OTH";
        particulars = particulars?.Trim();
        if (other && string.IsNullOrEmpty(particulars)) { Flash("Write the particulars for the Other charge", "error"); return Redirect("/Admin/Fees/AdhocUpload"); }

        List<WizLine> rows;
        try { rows = JsonSerializer.Deserialize<List<WizLine>>(lines, new JsonSerializerOptions { PropertyNameCaseInsensitive = true }) ?? []; }
        catch (JsonException) { rows = []; }
        var pick = (await Db.List<Students.EditModel.PickRow>("dbo.usp_Student_Pick")).ToDictionary(p => p.StudentId);
        var ok = new List<(string, decimal, string?)>();
        foreach (var r in rows)
        {
            if (!pick.TryGetValue(r.Sid.Trim(), out var s) || s.Status != "Active" || s.ClassName != cls.Name || (!string.IsNullOrEmpty(section) && s.Section != section)) continue;
            if (!decimal.TryParse(r.Amount, NumberStyles.Number, CultureInfo.InvariantCulture, out var amt) || amt <= 0) continue;
            var part = other ? (string.IsNullOrWhiteSpace(r.Part) ? particulars : r.Part.Trim()) : null;
            ok.Add((s.StudentId, Math.Round(amt, 2), part));
        }
        if (ok.Count == 0) { Flash("There are no valid rows to post", "error"); return Redirect("/Admin/Fees/AdhocUpload"); }

        AdhocPosted? res = null;
        var done = await Try(async () => res = await Db.One<AdhocPosted>("dbo.usp_Adhoc_Post", new
        {
            FeeHeadId = headId, FeeMonth = (byte)month, ClassLabel = cls.Name + (string.IsNullOrEmpty(section) ? "" : "-" + section),
            Remarks = other ? particulars : remarks?.Trim(), FileName = string.IsNullOrWhiteSpace(fileName) ? "upload" : fileName.Trim(),
            CreatedBy = UserName, Lines = Data.Db.AdhocLineList(ok)
        }));
        return Redirect(done && res != null ? $"/Admin/Fees/AdhocUpload?posted={res.BatchNo}" : "/Admin/Fees/AdhocUpload");
    }

    /// <summary>Manual entry: one charge for one student (a batch of one row).</summary>
    public async Task<IActionResult> OnPostManualAsync(string? sid, int headId, int month, decimal amount, string? particulars, string? remarks)
    {
        var back = $"/Admin/Fees/AdhocUpload?tab=manual&sid={Uri.EscapeDataString(sid ?? "")}";
        var head = (await AdhocHeads()).FirstOrDefault(h => h.FeeHeadId == headId);
        var s = (await Db.List<Students.EditModel.PickRow>("dbo.usp_Student_Pick")).FirstOrDefault(p => p.StudentId == sid);
        if (s == null) { Flash("Select a student", "error"); return Redirect(back); }
        if (head == null) { Flash("Choose an adhoc component", "error"); return Redirect(back); }
        if (amount <= 0) { Flash("Enter a valid amount", "error"); return Redirect(back); }
        var other = head.Code == "OTH";
        if (other && string.IsNullOrWhiteSpace(particulars)) { Flash("Write the particulars for the Other charge", "error"); return Redirect(back); }
        await Try(() => Db.Exec("dbo.usp_Adhoc_Post", new
        {
            FeeHeadId = headId, FeeMonth = (byte)Math.Clamp(month, 1, 12), ClassLabel = $"{s.ClassName}-{s.Section}",
            Remarks = other ? particulars!.Trim() : remarks?.Trim(), FileName = "manual entry", CreatedBy = UserName,
            Lines = Data.Db.AdhocLineList([(s.StudentId, Math.Round(amount, 2), other ? particulars!.Trim() : null)])
        }), $"Charge added to {s.Name}");
        return Redirect(back);
    }

    /// <summary>Existing adhoc charges of a student (AJAX).</summary>
    public async Task<IActionResult> OnGetExistingAsync(string sid) =>
        new JsonResult(await Db.List<AdhocCharge>("dbo.usp_Adhoc_ForStudent", new { StudentId = sid }));

    /// <summary>Adds a new adhoc fee head from the wizard or manual form (AJAX).</summary>
    public async Task<IActionResult> OnPostNewHeadAsync(string? name, string? code, string? description)
    {
        name = string.Join(' ', (name ?? "").Split(' ', StringSplitOptions.RemoveEmptyEntries));
        code = (code ?? "").Trim().ToUpperInvariant();
        if (name.Length == 0) return new JsonResult(new { ok = false, msg = "Enter a head name" });
        if (!System.Text.RegularExpressions.Regex.IsMatch(code, "^[A-Z0-9]{2,5}$")) return new JsonResult(new { ok = false, msg = "Code: 2–5 letters / digits" });
        try
        {
            await Db.Exec("dbo.usp_FeeHead_Save", new
            {
                FeeHeadId = (int?)null, Name = name, FeeType = "Adhoc", IsActive = true, Code = code,
                Description = string.IsNullOrWhiteSpace(description) ? "Adhoc head added by admin." : description.Trim(),
                DueDay = (byte)0, LateFine = 0m, Months = Data.Db.MonthList([])
            });
            var id = (await AdhocHeads()).First(h => h.Code == code).FeeHeadId;
            return new JsonResult(new { ok = true, id, name, code });
        }
        catch (Exception ex) when (Data.Db.UserMessage(ex) is { } msg) { return new JsonResult(new { ok = false, msg }); }
    }
}
