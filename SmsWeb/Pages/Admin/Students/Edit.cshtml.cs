using System.Text.RegularExpressions;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin.Students;

/// <summary>Add / update a student – mirrors the template's student-form: find student, details, academic, parents & guardian,
/// payable months, student-specific fee amounts and the portal password, saved in one go.</summary>
[Authorize(Roles = Roles.Office)]
public class EditModel(Db db, IWebHostEnvironment env) : AppPage(db)
{
    public static readonly string[] InactiveReasons = ["Completed Class 10", "Transferred", "Left school", "Long absence", "Other"];
    public static readonly string[] Relations = ["Father", "Mother", "Guardian", "Brother", "Uncle", "Other"];

    [BindProperty] public SmsWeb.Data.Student S { get; set; } = new();
    [BindProperty] public string? Password { get; set; }
    [BindProperty] public bool UseDefault { get; set; } = true;
    [BindProperty] public int[] Pm { get; set; } = [];
    [BindProperty] public IFormFile? Photo { get; set; }
    [BindProperty] public bool IsEdit { get; set; }

    public LedgerSummary Sum { get; set; } = new();
    public List<StudentCategory> Categories { get; set; } = [];
    public List<FeeHead> Heads { get; set; } = [];
    public List<FeeRule> Rules { get; set; } = [];
    public List<ClassMonth> ClassMonths { get; set; } = [];
    public List<IdSlot> NextIds { get; set; } = [];
    public List<RollSlot> NextRolls { get; set; } = [];
    public List<PickRow> Pick { get; set; } = [];
    public Dictionary<int, decimal> Overrides { get; set; } = [];
    public List<int> StudentMonths { get; set; } = [];
    public string? Saved { get; set; }

    public async Task<IActionResult> OnGetAsync(string? id, string? saved)
    {
        Saved = saved;
        if (!string.IsNullOrWhiteSpace(id))
        {
            var s = await Db.One<SmsWeb.Data.Student>("dbo.usp_Student_Get", new { StudentId = id.Trim() });
            if (s == null) { Flash($"No student found with ID {id}", "error"); return Redirect("/Admin/Students/Edit"); }
            S = s; IsEdit = true;
            await LoadStudentExtras(s.StudentId!);
        }
        else
        {
            S.SessionYear = Request.Query["session"] == (School.CurrentYear + 1).ToString() ? School.CurrentYear + 1 : School.CurrentYear;
            S.AdmissionDate = DateTime.Today;
            S.Relation = "Father";
            if (int.TryParse(Request.Query["classId"], out var cid)) S.ClassId = cid;
            if (Request.Query["section"] is { Count: > 0 } sec && IsSection(sec[0])) S.Section = sec[0]!;
        }
        await LoadLookups();
        if (!IsEdit)
        {
            if (S.ClassId == 0) S.ClassId = Classes.First().ClassId;
            S.CategoryId ??= Categories.FirstOrDefault()?.CategoryId;
        }
        return Page();
    }

    async Task LoadStudentExtras(string id)
    {
        (Sum, _) = await Db.Multi("dbo.usp_Student_Ledger", new { StudentId = id }, async g => (await g.ReadFirstAsync<LedgerSummary>(), 0));
        var fs = await Db.List<FeeStructureRow>("dbo.usp_Student_FeeStructure", new { StudentId = id });
        Overrides = fs.Where(f => f.Override.HasValue).GroupBy(f => f.FeeHeadId).ToDictionary(g => g.Key, g => g.First().Override!.Value);
        var m = await Db.One<StudentMonths>("dbo.usp_Student_PayableMonths", new { StudentId = id }) ?? new();
        UseDefault = !m.CustomMonths;
        StudentMonths = m.List;
    }

    async Task LoadLookups()
    {
        Categories = await Db.List<StudentCategory>("dbo.usp_StudentCategory_List");
        Heads = (await Db.List<FeeHead>("dbo.usp_FeeHead_List")).Where(h => h.FeeType != "Adhoc" && h.IsActive).ToList();
        Rules = await Db.List<FeeRule>("dbo.usp_FeeRule_List");
        (ClassMonths, _) = await Db.Multi("dbo.usp_PayableMonth_List", null, async g => ((await g.ReadAsync<ClassMonth>()).ToList(), 0));
        (NextIds, NextRolls) = await Db.Multi("dbo.usp_Student_NextIds", null, async g => ((await g.ReadAsync<IdSlot>()).ToList(), (await g.ReadAsync<RollSlot>()).ToList()));
        Pick = await Db.List<PickRow>("dbo.usp_Student_Pick");
    }

    public async Task<IActionResult> OnPostAsync()
    {
        var id = S.StudentId?.Trim();
        async Task<IActionResult> Back(string msg)
        {
            Flash(msg, "error");
            ModelState.AddModelError("", msg);
            if (IsEdit && id != null) await LoadStudentExtras(id);
            StudentMonths = Pm.ToList();
            Overrides = ReadOverrides();
            await LoadLookups();
            return Page();
        }
        if (string.IsNullOrWhiteSpace(S.Name)) return await Back("Name is required.");
        if (string.IsNullOrEmpty(id) || !Regex.IsMatch(id, @"^\d{6,10}$")) return await Back("Student ID must be 6–10 digits.");
        var existing = await Db.One<SmsWeb.Data.Student>("dbo.usp_Student_Get", new { StudentId = id });
        if (!IsEdit && existing != null) return await Back($"Student ID {id} already exists.");
        if (IsEdit && existing == null) return await Back($"Student {id} not found.");
        if (string.IsNullOrWhiteSpace(S.Phone) || !Regex.IsMatch(S.Phone.Trim(), @"^01\d{9}$")) return await Back("Enter an 11-digit mobile number (01XXXXXXXXX).");
        var year = IsEdit ? existing!.SessionYear : S.SessionYear;
        if (S.AdmissionDate.HasValue && S.AdmissionDate.Value.Year > year) return await Back($"Admission date is after session {year}.");
        if (!UseDefault && Pm.Length == 0) return await Back("Select at least one payable month, or use the class default.");

        string? photoPath = null, savedFile = null;
        if (Photo is { Length: > 0 })
        {
            var ext = Path.GetExtension(Photo.FileName).ToLowerInvariant();
            if (ext is not (".jpg" or ".jpeg" or ".png" or ".webp" or ".gif") || !Photo.ContentType.StartsWith("image/")) return await Back("The photo must be a JPG, PNG, WEBP or GIF image.");
            if (Photo.Length > 2 * 1024 * 1024) return await Back("The photo must be smaller than 2 MB.");
            var dir = Path.Combine(env.WebRootPath, "uploads", "students");
            Directory.CreateDirectory(dir);
            foreach (var old in Directory.GetFiles(dir, id + ".*")) System.IO.File.Delete(old);
            savedFile = Path.Combine(dir, id + ext);
            await using (var fs = System.IO.File.Create(savedFile)) await Photo.CopyToAsync(fs);
            photoPath = $"/uploads/students/{id}{ext}?v={DateTime.Now.Ticks}";
        }

        // the form has no guardian fields: keep what an existing student has, otherwise the father (or mother) is the guardian
        string? father = S.FatherName?.Trim(), mother = S.MotherName?.Trim();
        var guardian = IsEdit && !string.IsNullOrEmpty(existing!.Guardian) ? existing.Guardian : !string.IsNullOrEmpty(father) ? father : string.IsNullOrEmpty(mother) ? null : mother;
        var relation = IsEdit && !string.IsNullOrEmpty(existing!.Guardian) ? existing.Relation : !string.IsNullOrEmpty(father) ? "Father" : string.IsNullOrEmpty(mother) ? null : "Mother";
        var ovr = ReadOverrides();
        var ok = await Try(() => Db.Exec("dbo.usp_Student_Save", new
        {
            StudentId = id, Name = S.Name.Trim(), S.Gender, S.DateOfBirth, S.BloodGroup, S.ClassId, S.Section, S.Roll, S.ShiftId,
            Guardian = guardian, Relation = relation, Phone = S.Phone?.Trim(), Email = S.Email?.Trim(), Address = S.Address?.Trim(),
            S.AdmissionDate, SessionYear = year, Password = string.IsNullOrEmpty(Password) ? null : Password,
            FatherName = father, MotherName = mother, S.CategoryId, PhotoPath = photoPath,
            S.Status, InactiveReason = S.Status == "Inactive" ? S.InactiveReason : null, InactiveNote = S.Status == "Inactive" ? S.InactiveNote?.Trim() : null,
            SetMonths = true, CustomMonths = !UseDefault, Months = Data.Db.MonthList(UseDefault ? [] : Pm),
            SetOverrides = true, Overrides = Data.Db.FeeOverrideList(ovr.Select(o => (o.Key, o.Value)))
        }));
        if (!ok)
        {
            if (savedFile != null && System.IO.File.Exists(savedFile)) System.IO.File.Delete(savedFile);
            if (IsEdit) await LoadStudentExtras(id);
            StudentMonths = Pm.ToList(); Overrides = ovr;
            await LoadLookups();
            return Page();
        }
        return Redirect($"/Admin/Students/Edit?id={id}&saved={(IsEdit ? "updated" : "added")}");
    }

    /// <summary>Student-specific amounts are posted as ovr_{feeHeadId}; blank = inherit.</summary>
    Dictionary<int, decimal> ReadOverrides()
    {
        var d = new Dictionary<int, decimal>();
        foreach (var key in Request.Form.Keys.Where(k => k.StartsWith("ovr_")))
            if (int.TryParse(key[4..], out var hid) && decimal.TryParse(Request.Form[key], out var amt) && amt >= 0) d[hid] = Math.Round(amt);
        return d;
    }

    public class IdSlot { public int ClassId { get; set; } public int SessionYear { get; set; } public string NextId { get; set; } = ""; }
    public class RollSlot { public int ClassId { get; set; } public string Section { get; set; } = ""; public int ShiftId { get; set; } public int SessionYear { get; set; } public int NextRoll { get; set; } }
    public class PickRow
    {
        public string StudentId { get; set; } = "";
        public string Name { get; set; } = "";
        public string ClassName { get; set; } = "";
        public string Section { get; set; } = "";
        public int Roll { get; set; }
        public string? Phone { get; set; }
        public string Status { get; set; } = "";
        public string? PhotoPath { get; set; }
        public int SessionYear { get; set; }
        public string? ShiftName { get; set; }
    }
}
