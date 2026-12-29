using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin.Exams;

/// <summary>Exam Setup: class-wise subjects and teachers, exam terms, full marks per term and class, and a teacher-wise view.</summary>
[Authorize(Roles = Roles.Office)]
public class SetupModel(Db db) : AppPage(db)
{
    [BindProperty(SupportsGet = true)] public string Tab { get; set; } = "sub";
    [BindProperty(SupportsGet = true)] public int ClassId { get; set; }
    [BindProperty(SupportsGet = true)] public int TermId { get; set; }
    [BindProperty(SupportsGet = true)] public int FClassId { get; set; }

    public List<SubjectRow> All { get; set; } = [];
    public List<SubjectRow> Rows => All.Where(s => s.ClassId == ClassId).ToList();
    public List<StaffRow> Teachers { get; set; } = [];
    public List<Term> Terms { get; set; } = [];
    public Term? FTerm => Terms.FirstOrDefault(t => t.TermId == TermId);
    public List<ClassItem> FClasses => FTerm == null ? [] : Classes.Where(c => FTerm.HeldFor(c.ClassId)).ToList();
    public List<FullMarkRow> FullRows { get; set; } = [];
    public List<ClassTeacherRow> ClassTeachers { get; set; } = [];

    public static readonly string[] Suggest = ["Bangla", "English", "Mathematics", "Science", "Social Science", "ICT", "Religion", "Drawing",
        "General Knowledge", "Physical Education", "Arabic", "Higher Mathematics", "Physics", "Chemistry", "Biology", "Agriculture", "Home Science"];

    public Dictionary<string, string> State => new()
    {
        ["tab"] = Tab, ["classId"] = ClassId.ToString(), ["termId"] = TermId.ToString(), ["fClassId"] = FClassId.ToString()
    };

    IActionResult Home(string tab) { Tab = tab; return Redirect("/Admin/Exams/Setup?" + string.Join("&", State.Select(kv => $"{kv.Key}={kv.Value}"))); }

    public async Task OnGetAsync()
    {
        if (Tab is not ("sub" or "term" or "full" or "teach")) Tab = "sub";
        if (!Classes.Any(c => c.ClassId == ClassId)) ClassId = Classes.ElementAtOrDefault(2)?.ClassId ?? Classes.First().ClassId;
        All = await Db.List<SubjectRow>("dbo.usp_Subject_List");
        Teachers = (await Db.List<StaffRow>("dbo.usp_Staff_List")).Where(t => t.Status == "Active" && StaffRow.Academic(t.Designation)).ToList();
        Terms = await Db.List<Term>("dbo.usp_Term_List", new { Year = School.CurrentYear });
        ClassTeachers = await Db.List<ClassTeacherRow>("dbo.usp_ClassTeacher_List");
        if (FTerm == null) TermId = (Terms.FirstOrDefault(t => t.IsOpen) ?? Terms.FirstOrDefault())?.TermId ?? 0;
        if (!FClasses.Any(c => c.ClassId == FClassId)) FClassId = FClasses.FirstOrDefault()?.ClassId ?? 0;
        if (TermId > 0 && FClassId > 0) FullRows = await Db.List<FullMarkRow>("dbo.usp_FullMark_List", new { TermId, ClassId = FClassId });
    }

    /* ---------- subjects & teachers ---------- */
    public async Task<IActionResult> OnPostAddAsync(string? name)
    {
        name = name?.Trim();
        if (string.IsNullOrEmpty(name)) { Flash("Enter the subject name", "error"); return Home("sub"); }
        await Try(() => Db.Exec("dbo.usp_Subject_Save", new { SubjectId = (int?)null, ClassId, Name = name, TeacherStaffId = (string?)null }),
            $"{name} added to {Classes.FirstOrDefault(c => c.ClassId == ClassId)?.Name}");
        return Home("sub");
    }

    /// <summary>Inline rename (AJAX): keeps the subject teacher.</summary>
    public async Task<IActionResult> OnPostRenameAsync(int subjectId, string? name)
    {
        name = name?.Trim();
        var s = (await Db.List<SubjectRow>("dbo.usp_Subject_List", new { ClassId })).FirstOrDefault(x => x.SubjectId == subjectId);
        if (s == null) return new JsonResult(new { ok = false, msg = "Subject not found" });
        if (string.IsNullOrEmpty(name)) return new JsonResult(new { ok = false, msg = "Enter the subject name", name = s.Name });
        try
        {
            await Db.Exec("dbo.usp_Subject_Save", new { SubjectId = subjectId, ClassId, Name = name, TeacherStaffId = s.TeacherStaffId });
            return new JsonResult(new { ok = true, msg = "Subject renamed", name });
        }
        catch (Exception ex) when (Data.Db.UserMessage(ex) is { } msg) { return new JsonResult(new { ok = false, msg, name = s.Name }); }
    }

    /// <summary>Tag / untag the subject teacher (AJAX).</summary>
    public async Task<IActionResult> OnPostTeacherAsync(int subjectId, string? teacherStaffId)
    {
        await Db.Exec("dbo.usp_Subject_SetTeacher", new { SubjectId = subjectId, TeacherStaffId = string.IsNullOrEmpty(teacherStaffId) ? null : teacherStaffId });
        return new JsonResult(new { ok = true });
    }

    public async Task<IActionResult> OnPostMoveAsync(int subjectId, int dir)
    {
        await Db.Exec("dbo.usp_Subject_Move", new { SubjectId = subjectId, Direction = dir });
        return Home("sub");
    }

    public async Task<IActionResult> OnPostRemoveAsync(int subjectId)
    {
        await Try(() => Db.Exec("dbo.usp_Subject_Remove", new { SubjectId = subjectId }), "Subject removed");
        return Home("sub");
    }

    public async Task<IActionResult> OnPostCopyAsync(int[] to, bool withTeachers)
    {
        var list = to.Where(c => c != ClassId).Distinct().ToList();
        if (list.Count == 0) { Flash("Choose at least one class", "error"); return Home("sub"); }
        foreach (var c in list)
            await Db.Exec("dbo.usp_Subject_CopyToClass", new { FromClassId = ClassId, ToClassId = c, WithTeachers = withTeachers });
        Flash($"Copied to {list.Count} class{(list.Count > 1 ? "es" : "")}");
        return Home("sub");
    }

    /* ---------- teacher-wise ---------- */
    /// <summary>Set / clear the class teacher of one class-section (AJAX).</summary>
    public async Task<IActionResult> OnPostClassTeacherAsync(int cls, string section, int shiftId, string? staffId)
    {
        try
        {
            await Db.Exec("dbo.usp_ClassTeacher_Set", new { ClassId = cls, Section = section, ShiftId = shiftId, StaffId = string.IsNullOrEmpty(staffId) ? null : staffId });
            return new JsonResult(new { ok = true });
        }
        catch (Exception ex) when (Data.Db.UserMessage(ex) is { } msg) { return new JsonResult(new { ok = false, msg }); }
    }

    /// <summary>Tag the ticked subjects of any class to one teacher; their other subjects are untagged.</summary>
    public async Task<IActionResult> OnPostTagSubjectsAsync(string staffId, int[] subjectIds)
    {
        var name = (await Db.List<StaffRow>("dbo.usp_Staff_List")).FirstOrDefault(t => t.StaffId == staffId)?.Name ?? staffId;
        await Try(() => Db.Exec("dbo.usp_Subject_TagTeacher", new { StaffId = staffId, SubjectIds = Data.Db.IdList(subjectIds) }),
            $"{name}: {subjectIds.Distinct().Count()} subject(s) tagged");
        return Home("teach");
    }

    /* ---------- exam terms ---------- */
    public async Task<IActionResult> OnPostTermSaveAsync(int? id, string? name, DateTime? examDate, string? status, int[] classes, bool copyFull)
    {
        name = name?.Trim();
        if (string.IsNullOrEmpty(name)) { Flash("Enter the exam name", "error"); return Home("term"); }
        var terms = await Db.List<Term>("dbo.usp_Term_List", new { Year = School.CurrentYear });
        var old = id == null ? null : terms.FirstOrDefault(t => t.TermId == id);
        if (id != null && old == null) { Flash("Exam term not found", "error"); return Home("term"); }
        int? copyFrom = id == null && copyFull ? terms.LastOrDefault()?.TermId : null;
        var csv = string.Join(",", classes.Where(c => Classes.Any(x => x.ClassId == c)).Distinct());
        await Try(() => Db.Exec("dbo.usp_Term_Save", new
        {
            TermId = id, Name = name, ExamDate = examDate, IsOpen = status != "Closed", IsPublished = old?.IsPublished ?? false,
            CopyFullMarksFrom = copyFrom, ClassCsv = csv
        }), id == null ? "Exam term added" : "Exam term updated");
        return Home("term");
    }

    public async Task<IActionResult> OnPostTermFlagAsync(int id, string flag)
    {
        var t = (await Db.List<Term>("dbo.usp_Term_List")).FirstOrDefault(x => x.TermId == id);
        if (t == null) { Flash("Exam term not found", "error"); return Home("term"); }
        if (flag == "open") t.IsOpen = !t.IsOpen; else t.IsPublished = !t.IsPublished;
        await Try(() => Db.Exec("dbo.usp_Term_Save", new { t.TermId, t.Name, t.ExamDate, t.IsOpen, t.IsPublished, CopyFullMarksFrom = (int?)null, ClassCsv = (string?)null }),
            flag == "open" ? $"{t.Name}: marks entry {(t.IsOpen ? "open" : "closed")}" : $"{t.Name} {(t.IsPublished ? "published" : "unpublished")}");
        return Home("term");
    }

    public async Task<IActionResult> OnPostTermDeleteAsync(int id)
    {
        await Try(() => Db.Exec("dbo.usp_Term_Delete", new { TermId = id }), "Exam term deleted");
        if (TermId == id) TermId = 0;
        return Home("term");
    }

    /* ---------- full marks ---------- */
    public async Task<IActionResult> OnPostFullAsync(int[] subjectId, decimal[] full, decimal[] pass, int[] copyTo)
    {
        if (subjectId.Length != full.Length || subjectId.Length != pass.Length) { Flash("Invalid full-mark data", "error"); return Home("full"); }
        var mine = await Db.List<FullMarkRow>("dbo.usp_FullMark_List", new { TermId, ClassId = FClassId });
        for (int i = 0; i < subjectId.Length; i++)
            if (full[i] < 0 || pass[i] < 0 || pass[i] > full[i])
            {
                Flash($"{mine.FirstOrDefault(m => m.SubjectId == subjectId[i])?.Name}: pass mark must be between 0 and the full mark", "error");
                return Home("full");
            }
        for (int i = 0; i < subjectId.Length; i++)
            if (mine.Any(m => m.SubjectId == subjectId[i]))
                await Db.Exec("dbo.usp_FullMark_Save", new { TermId, SubjectId = subjectId[i], FullMarks = full[i], PassMarks = pass[i] });
        var cls = Classes.FirstOrDefault(c => c.ClassId == FClassId)?.Name;
        var targets = copyTo.Where(c => c != FClassId).Distinct().ToList();
        if (targets.Count > 0)
        {
            mine = await Db.List<FullMarkRow>("dbo.usp_FullMark_List", new { TermId, ClassId = FClassId });
            foreach (var c in targets)
                foreach (var other in await Db.List<FullMarkRow>("dbo.usp_FullMark_List", new { TermId, ClassId = c }))
                    if (mine.FirstOrDefault(m => m.Code == other.Code) is { } src)
                        await Db.Exec("dbo.usp_FullMark_Save", new { TermId, other.SubjectId, src.FullMarks, src.PassMarks });
            Flash($"Saved and copied to {targets.Count} class{(targets.Count > 1 ? "es" : "")}");
        }
        else Flash($"Full marks saved · {cls}");
        return Home("full");
    }
}
