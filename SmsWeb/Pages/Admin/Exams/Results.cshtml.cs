using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;
using SmsWeb.Services;

namespace SmsWeb.Pages.Admin.Exams;

[Authorize(Roles = Roles.Office)]
public class ResultsModel(Db db, ResultService rs) : AppPage(db)
{
    [BindProperty(SupportsGet = true)] public int TermId { get; set; }
    [BindProperty(SupportsGet = true)] public int ClassId { get; set; }
    [BindProperty(SupportsGet = true)] public string? Section { get; set; }
    [BindProperty(SupportsGet = true)] public string? Status { get; set; }
    public List<Term> Terms { get; set; } = [];
    public ClassResult? Data { get; set; }
    public IEnumerable<StudentResult> View => (Data?.Rows ?? []).Where(r => string.IsNullOrEmpty(Status) || r.Status == Status)
        .OrderBy(r => r.ClassPos ?? 999).ThenBy(r => r.Student.Section).ThenBy(r => r.Student.Roll);

    public async Task OnGetAsync()
    {
        Terms = await Db.List<Term>("dbo.usp_Term_List", new { Year = School.CurrentYear });
        if (TermId == 0) TermId = (Terms.LastOrDefault(t => !t.IsOpen) ?? Terms.FirstOrDefault())?.TermId ?? 0;
        if (ClassId == 0) ClassId = Classes.FirstOrDefault(c => c.Name == "Class 5")?.ClassId ?? Classes.First().ClassId;
        if (TermId > 0) Data = await rs.ForClass(TermId, ClassId, Section);
    }
}
