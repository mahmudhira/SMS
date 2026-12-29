using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin.Notices;

[Authorize(Roles = Roles.Office)]
public class EditModel(Db db, IWebHostEnvironment env) : AppPage(db)
{
    [BindProperty(SupportsGet = true)] public int? Id { get; set; }
    public Notice N { get; set; } = new();
    public List<NoticeExamRow> Rows { get; set; } = [];
    /// <summary>Subjects of every class, to fill the exam schedule.</summary>
    public Dictionary<int, List<string>> SubjectsByClass { get; set; } = [];

    /// <summary>Notice categories, set by the admin in Settings.</summary>
    public List<string> Categories { get; set; } = [];

    async Task Lists()
    {
        SubjectsByClass = (await Db.List<SubjectRow>("dbo.usp_Subject_List")).GroupBy(s => s.ClassId).ToDictionary(g => g.Key, g => g.Select(s => s.Name).ToList());
        Categories = await LookupNames(LookupItem.NoticeCategory);
    }

    public async Task<IActionResult> OnGetAsync(string? cat)
    {
        await Lists();
        if (Id is int id)
        {
            var (n, rows) = await NoticeFiles.Load(Db, id);
            if (n == null) return NotFound();
            (N, Rows) = (n, rows);
        }
        else if (cat != null && Categories.Contains(cat)) N.Category = cat;
        return Page();
    }

    public async Task<IActionResult> OnPostAsync(Notice n, int[] classes, DateTime?[] exDate, TimeSpan?[] exStart, TimeSpan?[] exEnd, string?[] exSubject,
                                                 IFormFile? file, bool removeFile)
    {
        await Lists();
        Notice? old = null;
        if (Id is int id) { old = (await NoticeFiles.Load(Db, id)).N; if (old == null) return NotFound(); }
        var rows = new List<NoticeExamRow>();
        for (int i = 0; i < exSubject.Length; i++)
        {
            if (string.IsNullOrWhiteSpace(exSubject[i])) continue;
            if (i >= exDate.Length || exDate[i] is not { } d) { ModelState.AddModelError("", $"Row {i + 1}: enter the exam date"); continue; }
            TimeSpan? s = i < exStart.Length ? exStart[i] : null, e = i < exEnd.Length ? exEnd[i] : null;
            if (s != null && e != null && e <= s) ModelState.AddModelError("", $"Row {i + 1}: the end time must be after the start time");
            rows.Add(new NoticeExamRow { ExamDate = d, StartTime = s, EndTime = e, Subject = exSubject[i]!.Trim() });
        }
        string? path = old?.AttachmentPath, fname = old?.AttachmentName;
        if (file is { Length: > 0 })
        {
            var ext = Path.GetExtension(file.FileName).ToLowerInvariant();
            if (!NoticeFiles.Allowed.Contains(ext)) ModelState.AddModelError("", "Attachment must be PDF, image, Word or Excel");
            else if (file.Length > NoticeFiles.MaxBytes) ModelState.AddModelError("", "Attachment must be 5 MB or smaller");
        }
        if (!ModelState.IsValid || string.IsNullOrWhiteSpace(n.Title))
        {
            if (string.IsNullOrWhiteSpace(n.Title)) ModelState.AddModelError("", "Enter the notice title");
            Flash(ModelState.Values.SelectMany(v => v.Errors).First().ErrorMessage, "error");
            N = n; N.NoticeId = Id ?? 0; N.ClassCsv = string.Join(",", classes); N.AttachmentPath = path; N.AttachmentName = fname; Rows = rows;
            return Page();
        }
        string? newPath = null;
        if (file is { Length: > 0 }) { newPath = await NoticeFiles.Save(env, file); path = newPath; fname = Path.GetFileName(file.FileName); }
        else if (removeFile) { path = null; fname = null; }

        var csv = n.Audience == "Staff" ? "" : string.Join(",", classes.Where(c => Classes.Any(x => x.ClassId == c)).Distinct());
        int savedId = 0;
        var ok = await Try(async () => savedId = (await Db.List<int>("dbo.usp_Notice_Save", new
        {
            NoticeId = Id, n.Title, n.Body, Category = Categories.Contains(n.Category) ? n.Category : "General", n.Audience,
            n.PublishDate, n.ExpiryDate, n.IsPinned, AttachmentPath = path, AttachmentName = fname, ClassCsv = csv,
            Rows = Data.Db.NoticeExamList(rows), By = UserName
        })).First(), Id == null ? "Notice published" : "Notice updated");
        if (!ok)
        {
            NoticeFiles.Remove(env, newPath);
            N = n; N.NoticeId = Id ?? 0; N.ClassCsv = csv; N.AttachmentPath = old?.AttachmentPath; N.AttachmentName = old?.AttachmentName; Rows = rows;
            return Page();
        }
        if (old?.AttachmentPath != null && old.AttachmentPath != path) NoticeFiles.Remove(env, old.AttachmentPath);
        return Redirect($"/Admin/Notices/View?id={savedId}");
    }
}
