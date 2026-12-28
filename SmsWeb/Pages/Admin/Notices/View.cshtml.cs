using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin.Notices;

[Authorize(Roles = Roles.AllStaff)]
public class ViewModel(Db db) : AppPage(db)
{
    [BindProperty(SupportsGet = true)] public int Id { get; set; }
    public Notice N { get; set; } = new();
    public List<NoticeExamRow> Rows { get; set; } = [];
    public bool CanManage => Roles.Office.Split(',').Any(User.IsInRole);

    public async Task<IActionResult> OnGetAsync()
    {
        var (n, rows) = await NoticeFiles.Load(Db, Id);
        if (n == null || (!CanManage && (!n.IsLive || n.Audience == "Students"))) return NotFound();
        (N, Rows) = (n, rows);
        return Page();
    }
}
