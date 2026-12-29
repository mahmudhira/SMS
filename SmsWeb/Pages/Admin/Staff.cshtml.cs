using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin;

[Authorize(Roles = Roles.Office)]
public class StaffModel(Db db, IWebHostEnvironment env) : AppPage(db)
{
    public List<StaffRow> Rows { get; set; } = [];
    public Dictionary<string, List<SalaryRevision>> Revisions { get; set; } = [];
    public Dictionary<string, List<StaffEducation>> Education { get; set; } = [];
    public List<string> Designations { get; set; } = [];
    const int PhotoMax = 400 * 1024;   // the browser sends a cropped 320×320 picture, normally 15–40 KB

    public async Task OnGetAsync()
    {
        Rows = await Db.List<StaffRow>("dbo.usp_Staff_List");
        Designations = await LookupNames(LookupItem.Designation);
        foreach (var s in Rows) Revisions[s.StaffId] = await Db.List<SalaryRevision>("dbo.usp_StaffSalary_List", new { s.StaffId });
        Education = (await Db.List<StaffEducation>("dbo.usp_StaffEducation_List")).GroupBy(e => e.StaffId).ToDictionary(g => g.Key, g => g.ToList());
    }

    /// <summary>New salary from a date (increment, promotion). Months already paid keep what was paid.</summary>
    public async Task<IActionResult> OnPostRevisionAsync(string staffId, decimal amount, DateTime effectiveDate, string? note)
    {
        await Try(() => Db.Exec("dbo.usp_StaffSalary_Add", new { StaffId = staffId, Amount = amount, EffectiveDate = effectiveDate, Note = note, By = UserName }), $"Salary of {staffId} set to {Fmt.Money(amount)} from {Fmt.Date(effectiveDate)}");
        return Redirect("/Admin/Staff");
    }

    public async Task<IActionResult> OnPostDeleteRevisionAsync(int id)
    {
        await Try(() => Db.Exec("dbo.usp_StaffSalary_Delete", new { StaffSalaryId = id }), "Salary revision removed");
        return Redirect("/Admin/Staff");
    }

    /// <param name="photoData">Cropped picture as a data URL (WebP / JPEG / PNG); empty = keep the current one.</param>
    /// <param name="removePhoto">Takes the photo away.</param>
    /// <param name="education">JSON list from the education rows.</param>
    public async Task<IActionResult> OnPostAsync(StaffRow s, string? photoData, bool removePhoto, string? education)
    {
        byte[]? img = null; string? ext = null;
        if (!string.IsNullOrEmpty(photoData))
        {
            (img, ext) = DecodeImage(photoData);
            if (img == null) { Flash("The photo could not be read – choose a JPG, PNG or WebP picture", "error"); return Redirect("/Admin/Staff"); }
            if (img.Length > PhotoMax) { Flash("The photo is too large", "error"); return Redirect("/Admin/Staff"); }
        }
        string? id = null;
        var ok = await Try(async () => id = await Db.One<string>("dbo.usp_Staff_Save", new
        {
            StaffId = string.IsNullOrEmpty(s.StaffId) ? null : s.StaffId, s.Name, s.Designation, s.Gender, s.Phone, s.Email, s.Subject, s.JoinDate, s.Salary,
            s.Status, Remarks = StaffRow.Academic(s.Designation) ? s.Remarks : null, Education = string.IsNullOrWhiteSpace(education) ? "[]" : education
        }), string.IsNullOrEmpty(s.StaffId) ? "Staff added" : "Staff updated");
        if (ok && id != null && (img != null || removePhoto))
        {
            var dir = Path.Combine(env.WebRootPath, "uploads", "staff");
            Directory.CreateDirectory(dir);
            foreach (var old in Directory.GetFiles(dir, id + ".*")) System.IO.File.Delete(old);
            string? path = null;
            if (img != null)
            {
                await System.IO.File.WriteAllBytesAsync(Path.Combine(dir, id + ext), img);
                path = $"/uploads/staff/{id}{ext}?v={DateTime.Now.Ticks}";
            }
            await Db.Exec("dbo.usp_Staff_SetPhoto", new { StaffId = id, PhotoPath = path });
        }
        return Redirect("/Admin/Staff");
    }

    /// <summary>Bytes and file extension of a data URL, only when the bytes really are a WebP, JPEG or PNG picture.</summary>
    static (byte[]?, string?) DecodeImage(string dataUrl)
    {
        var comma = dataUrl.IndexOf(',');
        if (!dataUrl.StartsWith("data:image/") || comma < 0) return (null, null);
        byte[] b;
        try { b = Convert.FromBase64String(dataUrl[(comma + 1)..]); } catch (FormatException) { return (null, null); }
        if (b.Length > 12 && b[0] == 'R' && b[1] == 'I' && b[2] == 'F' && b[3] == 'F' && b[8] == 'W' && b[9] == 'E' && b[10] == 'B' && b[11] == 'P') return (b, ".webp");
        if (b.Length > 3 && b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF) return (b, ".jpg");
        if (b.Length > 8 && b[0] == 0x89 && b[1] == 'P' && b[2] == 'N' && b[3] == 'G') return (b, ".png");
        return (null, null);
    }
}
