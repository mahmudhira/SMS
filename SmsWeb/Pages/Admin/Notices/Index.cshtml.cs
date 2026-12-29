using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin.Notices;

/// <summary>Notice board: the office manages every notice, other staff read the live notices meant for staff.</summary>
[Authorize(Roles = Roles.AllStaff)]
public class IndexModel(Db db, IWebHostEnvironment env) : AppPage(db)
{
    [BindProperty(SupportsGet = true)] public string? Cat { get; set; }
    public List<string> Categories { get; set; } = [];
    [BindProperty(SupportsGet = true)] public string? Show { get; set; }
    public List<Notice> Rows { get; set; } = [];
    public bool CanManage => Roles.Office.Split(',').Any(User.IsInRole);

    public async Task OnGetAsync()
    {
        Rows = await Db.List<Notice>("dbo.usp_Notice_List", new { Scope = CanManage ? "Admin" : "Staff" });
        Categories = await LookupNames(LookupItem.NoticeCategory);
    }

    public async Task<IActionResult> OnPostDeleteAsync(int id)
    {
        if (!CanManage) return Forbid();
        var path = (await Db.List<string?>("dbo.usp_Notice_Delete", new { NoticeId = id })).FirstOrDefault();
        NoticeFiles.Remove(env, path);
        Flash("Notice deleted");
        return Redirect("/Admin/Notices");
    }

    public async Task<IActionResult> OnPostPinAsync(int id)
    {
        if (!CanManage) return Forbid();
        var (n, rows) = await NoticeFiles.Load(Db, id);
        if (n == null) return NotFound();
        await Db.Exec("dbo.usp_Notice_Save", new
        {
            n.NoticeId, n.Title, n.Body, n.Category, n.Audience, n.PublishDate, n.ExpiryDate, IsPinned = !n.IsPinned, n.AttachmentPath, n.AttachmentName,
            n.ClassCsv, Rows = Data.Db.NoticeExamList(rows), By = UserName
        });
        Flash(n.IsPinned ? "Notice unpinned" : "Notice pinned to the top");
        return Redirect("/Admin/Notices");
    }
}

/// <summary>Notice loading and attachment files under wwwroot/uploads/notices.</summary>
public static class NoticeFiles
{
    public static readonly string[] Allowed = [".pdf", ".jpg", ".jpeg", ".png", ".webp", ".doc", ".docx", ".xls", ".xlsx"];
    public const long MaxBytes = 5 * 1024 * 1024;

    public static async Task<(Notice? N, List<NoticeExamRow> Rows)> Load(Db db, int id) =>
        await db.Multi("dbo.usp_Notice_Get", new { NoticeId = id }, async g => (await g.ReadFirstOrDefaultAsync<Notice>(), (await g.ReadAsync<NoticeExamRow>()).ToList()));

    public static async Task<string> Save(IWebHostEnvironment env, IFormFile file)
    {
        var ext = Path.GetExtension(file.FileName).ToLowerInvariant();
        var dir = Path.Combine(env.WebRootPath, "uploads", "notices");
        Directory.CreateDirectory(dir);
        var name = $"{DateTime.Now:yyyyMMddHHmmss}-{Guid.NewGuid().ToString("N")[..8]}{ext}";
        await using (var fs = File.Create(Path.Combine(dir, name))) await file.CopyToAsync(fs);
        return "/uploads/notices/" + name;
    }

    public static void Remove(IWebHostEnvironment env, string? path)
    {
        if (string.IsNullOrEmpty(path) || !path.StartsWith("/uploads/notices/")) return;
        var full = Path.Combine(env.WebRootPath, "uploads", "notices", Path.GetFileName(path));
        if (File.Exists(full)) File.Delete(full);
    }
}
