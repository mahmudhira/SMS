using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin.Exams;

[Authorize(Roles = Roles.Office)]
public class FullMarksModel(Db db) : AppPage(db)
{
    [BindProperty(SupportsGet = true)] public int TermId { get; set; }
    [BindProperty(SupportsGet = true)] public int ClassId { get; set; }
    public List<Term> Terms { get; set; } = [];
    public List<FullMarkRow> Rows { get; set; } = [];

    public async Task OnGetAsync()
    {
        Terms = await Db.List<Term>("dbo.usp_Term_List", new { Year = School.CurrentYear });
        if (TermId == 0) TermId = (Terms.LastOrDefault(t => t.IsOpen) ?? Terms.LastOrDefault())?.TermId ?? 0;
        if (ClassId == 0) ClassId = Classes.First().ClassId;
        if (TermId > 0) Rows = await Db.List<FullMarkRow>("dbo.usp_FullMark_List", new { TermId, ClassId });
    }

    public async Task<IActionResult> OnPostAsync(int[] subjectId, decimal[] full, decimal[] pass, int[] copyTo)
    {
        var ok = true;
        for (int i = 0; i < subjectId.Length; i++)
            ok &= await Try(() => Db.Exec("dbo.usp_FullMark_Save", new { TermId, SubjectId = subjectId[i], FullMarks = full[i], PassMarks = pass[i] }));
        // copy to same-coded subjects of other classes
        if (ok && copyTo.Length > 0)
        {
            var mine = await Db.List<FullMarkRow>("dbo.usp_FullMark_List", new { TermId, ClassId });
            foreach (var c in copyTo)
                foreach (var other in await Db.List<FullMarkRow>("dbo.usp_FullMark_List", new { TermId, ClassId = c }))
                    if (mine.FirstOrDefault(m => m.Code == other.Code) is { } src)
                        await Db.Exec("dbo.usp_FullMark_Save", new { TermId, other.SubjectId, src.FullMarks, src.PassMarks });
        }
        if (ok) Flash(copyTo.Length > 0 ? $"Full marks saved and copied to {copyTo.Length} class(es)" : "Full marks saved");
        return Redirect($"/Admin/Exams/FullMarks?termId={TermId}&classId={ClassId}");
    }
}
