using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;
using SmsWeb.Services;

namespace SmsWeb.Pages.Admin.Students;

/// <summary>Year-end promotion to the next class and session. Students with dues are blocked unless the office gives a reason.</summary>
[Authorize(Roles = Roles.Office)]
public class PromotionModel(Db db, ResultService rs) : AppPage(db)
{
    [BindProperty(SupportsGet = true)] public int? ClassId { get; set; }
    [BindProperty(SupportsGet = true)] public string? Section { get; set; }
    public List<PromotionRow> Rows { get; set; } = [];
    public Dictionary<string, StudentResult> Results { get; set; } = [];
    public string? ResultTerm { get; set; }
    public ClassItem From { get; set; } = new();
    public ClassItem? Next { get; set; }

    public async Task OnGetAsync()
    {
        ClassId ??= Classes.FirstOrDefault(c => c.Name == "Class 5")?.ClassId ?? Classes[0].ClassId;
        From = Classes.First(c => c.ClassId == ClassId);
        Next = Classes.Where(c => c.SortOrder > From.SortOrder).OrderBy(c => c.SortOrder).FirstOrDefault();
        Rows = await Db.List<PromotionRow>("dbo.usp_Promotion_List", new { ClassId, Section = string.IsNullOrEmpty(Section) ? null : Section });
        // latest published result of the session, to help decide
        var term = (await Db.List<Term>("dbo.usp_Term_List", new { Year = School.CurrentYear })).Where(t => t.IsPublished).OrderByDescending(t => t.SortOrder).FirstOrDefault();
        if (term != null)
        {
            ResultTerm = term.Name;
            Results = (await rs.ForClass(term.TermId, ClassId.Value)).Rows.ToDictionary(r => r.Student.StudentId);
        }
    }

    public async Task<IActionResult> OnPostAsync(string[] sid, int? toClassId, string? mode)
    {
        int ok = 0; var errors = new List<string>();
        foreach (var id in sid)
        {
            var reason = Request.Form["ovr-" + id].ToString();
            if (await Try(() => Db.Exec("dbo.usp_Student_Promote", new { StudentId = id, ToClassId = mode == "complete" ? null : toClassId, OverrideReason = string.IsNullOrWhiteSpace(reason) ? null : reason, By = UserName })))
                ok++;
            else errors.Add(id);
        }
        if (sid.Length == 0) Flash("Select students to promote", "error");
        else if (errors.Count == 0) Flash(mode == "complete" ? $"{ok} student(s) marked completed and inactive" : $"{ok} student(s) promoted to session {School.CurrentYear + 1}");
        else Flash($"{ok} done · {errors.Count} not promoted: {string.Join(", ", errors.Take(5))}{(errors.Count > 5 ? "…" : "")} – check dues / override", "warning");
        return Redirect($"/Admin/Students/Promotion?classId={ClassId}&section={Section}");
    }

    public async Task<IActionResult> OnPostUndoAsync(string id)
    {
        await Try(() => Db.Exec("dbo.usp_Student_UndoPromotion", new { StudentId = id }), $"Promotion of {id} undone");
        return Redirect($"/Admin/Students/Promotion?classId={ClassId}&section={Section}");
    }

    public async Task<IActionResult> OnPostReactivateAsync(string id)
    {
        await Try(() => Db.Exec("dbo.usp_Student_SetStatus", new { StudentId = id, Status = "Active", Reason = (string?)null }), $"{id} is active again");
        return Redirect($"/Admin/Students/Promotion?classId={ClassId}&section={Section}");
    }
}
