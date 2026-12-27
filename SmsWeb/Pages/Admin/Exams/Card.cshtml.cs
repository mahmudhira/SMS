using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;
using SmsWeb.Services;

namespace SmsWeb.Pages.Admin.Exams;

/// <summary>Printable result cards: one student (?sid=) or a whole class / section (?classId=&section=). termId=0 = progress report of all terms.</summary>
[Authorize(Roles = Roles.Office)]
public class CardModel(Db db, ResultService rs) : AppPage(db)
{
    [BindProperty(SupportsGet = true)] public int TermId { get; set; }
    [BindProperty(SupportsGet = true)] public string? Sid { get; set; }
    [BindProperty(SupportsGet = true)] public int ClassId { get; set; }
    [BindProperty(SupportsGet = true)] public string? Section { get; set; }
    public List<Term> Terms { get; set; } = [];
    public List<(StudentResult R, Term T)> Cards { get; set; } = [];
    public List<List<(Term T, StudentResult R)>> Progress { get; set; } = [];
    public string? Message { get; set; }

    public async Task OnGetAsync()
    {
        Terms = await Db.List<Term>("dbo.usp_Term_List", new { Year = School.CurrentYear });
        if (!string.IsNullOrEmpty(Sid))
        {
            var s = await Db.One<SmsWeb.Data.Student>("dbo.usp_Student_Get", new { StudentId = Sid.Trim() });
            if (s == null) { Message = $"Student {Sid} not found."; return; }
            ClassId = s.ClassId; Sid = s.StudentId;
        }
        if (ClassId == 0) { Message = "Search a student or choose a class."; return; }
        var terms = TermId == 0 ? Terms : Terms.Where(t => t.TermId == TermId).ToList();
        var results = new List<(Term, ClassResult)>();
        foreach (var t in terms) results.Add((t, await rs.ForClass(t.TermId, ClassId)));
        var students = results.FirstOrDefault().Item2?.Rows.Select(r => r.Student)
            .Where(st => (Sid == null || st.StudentId == Sid) && (Sid != null || string.IsNullOrEmpty(Section) || st.Section == Section))
            .OrderBy(st => st.Section).ThenBy(st => st.Roll).ToList() ?? [];
        if (!students.Any()) { Message = "No active students for this selection."; return; }
        foreach (var st in students)
        {
            var mine = results.Select(x => (x.Item1, x.Item2.Rows.First(r => r.Student.StudentId == st.StudentId))).ToList();
            if (TermId == 0) Progress.Add(mine); else Cards.Add((mine[0].Item2, mine[0].Item1));
        }
    }
}
