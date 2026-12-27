using System.Globalization;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin.Exams;

/// <summary>Marks entry. Admin / Manager: any subject. Teacher: only subjects tagged to them, and only while the term is open.</summary>
[Authorize(Roles = Roles.Marks)]
public class MarksModel(Db db) : AppPage(db)
{
    [BindProperty(SupportsGet = true)] public int TermId { get; set; }
    [BindProperty(SupportsGet = true)] public int SubjectId { get; set; }
    [BindProperty(SupportsGet = true)] public string? Section { get; set; }
    public List<Term> Terms { get; set; } = [];
    public List<SubjectRow> Subjects { get; set; } = [];
    public MarkSheetHeader? Head { get; set; }
    public List<MarkSheetRow> Rows { get; set; } = [];
    public bool CanEdit { get; set; }
    public string? ReadOnlyReason { get; set; }

    async Task Load()
    {
        Terms = await Db.List<Term>("dbo.usp_Term_List", new { Year = School.CurrentYear });
        if (TermId == 0) TermId = (Terms.LastOrDefault(t => t.IsOpen) ?? Terms.LastOrDefault())?.TermId ?? 0;
        Subjects = IsTeacher
            ? await Db.List<SubjectRow>("dbo.usp_Teacher_Subjects", new { StaffId, TermId })
            : await Db.List<SubjectRow>("dbo.usp_Subject_List");
        if (Terms.FirstOrDefault(t => t.TermId == TermId) is { } term) Subjects = Subjects.Where(s => term.HeldFor(s.ClassId)).ToList();
        if (IsTeacher)   // progress for the teacher's cards
            foreach (var s in Subjects) s.TeacherStaffId = StaffId;
        if (SubjectId == 0 || !Subjects.Any(s => s.SubjectId == SubjectId)) SubjectId = Subjects.FirstOrDefault()?.SubjectId ?? 0;
        if (TermId == 0 || SubjectId == 0) return;
        (Head, Rows) = await Db.Multi("dbo.usp_Mark_Sheet", new { TermId, SubjectId, Section = string.IsNullOrEmpty(Section) ? null : Section },
            async g => (await g.ReadFirstOrDefaultAsync<MarkSheetHeader>(), (await g.ReadAsync<MarkSheetRow>()).ToList()));
        if (Head == null) return;
        if (IsTeacher && Head.TeacherStaffId != StaffId) ReadOnlyReason = "You are not the subject teacher of this subject, so the sheet is read-only.";
        else if (IsTeacher && !Head.IsOpen) ReadOnlyReason = $"{Head.TermName} is closed. Marks can no longer be changed — ask the admin if a correction is needed.";
        CanEdit = ReadOnlyReason == null;
    }

    public async Task OnGetAsync() => await Load();

    public async Task<IActionResult> OnPostAsync(string[] sid, string[] mark)
    {
        await Load();
        var back = $"/Admin/Exams/Marks?termId={TermId}&subjectId={SubjectId}&section={Section}";
        if (!CanEdit || Head == null) { Flash(ReadOnlyReason ?? "This sheet is read-only", "error"); return Redirect(back); }
        var rows = new List<(string, decimal?, bool)>();
        for (int i = 0; i < sid.Length; i++)
        {
            var x = (i < mark.Length ? mark[i] : "")?.Trim().ToUpperInvariant() ?? "";
            if (x == "") rows.Add((sid[i], null, false));
            else if (x is "AB" or "A") rows.Add((sid[i], null, true));
            else if (decimal.TryParse(x, NumberStyles.Number, CultureInfo.InvariantCulture, out var v) && v >= 0 && v <= Head.FullMarks) rows.Add((sid[i], Math.Round(v * 2) / 2, false));
            else { Flash($"Invalid mark “{mark[i]}” – type 0 to {Head.FullMarks:0.##} or AB", "error"); return Redirect(back); }
        }
        await Try(() => Db.Exec("dbo.usp_Mark_Save", new { TermId, SubjectId, Marks = Db.MarkList(rows), EnteredBy = UserName }),
            $"Marks saved · {rows.Count(r => r.Item2 != null || r.Item3)} student(s)");
        return Redirect(back);
    }
}
