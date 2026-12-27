using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin.Exams;

[Authorize(Roles = Roles.Office)]
public class TermsModel(Db db) : AppPage(db)
{
    public List<Term> Terms { get; set; } = [];
    public async Task OnGetAsync() => Terms = await Db.List<Term>("dbo.usp_Term_List", new { Year = School.CurrentYear });

    public async Task<IActionResult> OnPostSaveAsync(int? termId, string name, DateTime? examDate, bool isOpen, bool isPublished, bool copyFull)
    {
        if (string.IsNullOrWhiteSpace(name)) { Flash("Enter the exam name", "error"); return Redirect("/Admin/Exams/Terms"); }
        int? copyFrom = null;
        if (termId == null && copyFull) copyFrom = (await Db.List<Term>("dbo.usp_Term_List", new { Year = School.CurrentYear })).LastOrDefault()?.TermId;
        await Try(() => Db.Exec("dbo.usp_Term_Save", new { TermId = termId, Name = name.Trim(), ExamDate = examDate, IsOpen = isOpen, IsPublished = isPublished, CopyFullMarksFrom = copyFrom }),
            termId == null ? "Exam term added" : "Exam term updated");
        return Redirect("/Admin/Exams/Terms");
    }

    public async Task<IActionResult> OnPostFlagAsync(int termId, string flag)
    {
        var t = (await Db.List<Term>("dbo.usp_Term_List")).First(x => x.TermId == termId);
        if (flag == "open") t.IsOpen = !t.IsOpen; else t.IsPublished = !t.IsPublished;
        await Try(() => Db.Exec("dbo.usp_Term_Save", new { t.TermId, t.Name, t.ExamDate, t.IsOpen, t.IsPublished, CopyFullMarksFrom = (int?)null }),
            flag == "open" ? $"{t.Name}: marks entry {(t.IsOpen ? "opened" : "closed")}" : $"{t.Name} {(t.IsPublished ? "published – students can see it" : "unpublished")}");
        return Redirect("/Admin/Exams/Terms");
    }

    public async Task<IActionResult> OnPostDeleteAsync(int termId)
    {
        await Try(() => Db.Exec("dbo.usp_Term_Delete", new { TermId = termId }), "Exam term deleted");
        return Redirect("/Admin/Exams/Terms");
    }
}
