using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;
using SmsWeb.Pages.Admin.Notices;

namespace SmsWeb.Pages.Student;

/// <summary>Live notices for the student's class; ?id= opens one.</summary>
public class NoticesModel(Db db) : StudentPage(db)
{
    [BindProperty(SupportsGet = true)] public int? Id { get; set; }
    public List<Notice> Rows { get; set; } = [];
    public Notice? N { get; set; }
    public List<NoticeExamRow> ExamRows { get; set; } = [];

    public async Task<IActionResult> OnGetAsync()
    {
        await LoadMe();
        Rows = await Db.List<Notice>("dbo.usp_Notice_List", new { Scope = "Student", Me.ClassId });
        if (Id is int id)
        {
            if (!Rows.Any(r => r.NoticeId == id)) return NotFound();
            (N, ExamRows) = await NoticeFiles.Load(Db, id);
        }
        return Page();
    }
}
