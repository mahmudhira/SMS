using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin;

[Authorize(Roles = Roles.Admin)]
public class SettingsModel(Db db, IWebHostEnvironment env) : AppPage(db)
{
    static readonly string[] LogoTypes = [".png", ".jpg", ".jpeg", ".webp"];
    const long LogoMax = 2 * 1024 * 1024;

    public List<SectionItem> AllSections { get; set; } = [];
    public async Task OnGetAsync() => AllSections = await Db.List<SectionItem>("dbo.usp_Section_List");

    public async Task<IActionResult> OnPostSectionAsync(int? id, string? name, bool isActive = true)
    {
        await Try(() => Db.Exec("dbo.usp_Section_Save", new { SectionId = id, Name = name ?? "", IsActive = isActive }), id == null ? $"Section {name?.Trim()} added" : "Section updated");
        return Redirect("/Admin/Settings#sections");
    }

    public async Task<IActionResult> OnPostSectionMoveAsync(int id, int dir)
    {
        await Db.Exec("dbo.usp_Section_Move", new { SectionId = id, Direction = dir });
        return Redirect("/Admin/Settings#sections");
    }

    public async Task<IActionResult> OnPostSectionDeleteAsync(int id)
    {
        await Try(() => Db.Exec("dbo.usp_Section_Delete", new { SectionId = id }), "Section removed");
        return Redirect("/Admin/Settings#sections");
    }
    /// <summary>Uploads a new school logo (PNG, JPG or WebP, up to 2 MB); the old uploaded file is removed.</summary>
    public async Task<IActionResult> OnPostLogoAsync(IFormFile? logo)
    {
        var ext = System.IO.Path.GetExtension(logo?.FileName ?? "").ToLowerInvariant();
        if (logo == null || logo.Length == 0) { Flash("Choose a logo image", "error"); return Redirect("/Admin/Settings"); }
        if (!LogoTypes.Contains(ext) || !(logo.ContentType ?? "").StartsWith("image/")) { Flash("The logo must be a PNG, JPG or WebP image", "error"); return Redirect("/Admin/Settings"); }
        if (logo.Length > LogoMax) { Flash("The logo must be 2 MB or smaller", "error"); return Redirect("/Admin/Settings"); }
        var dir = System.IO.Path.Combine(env.WebRootPath, "uploads", "logo");
        Directory.CreateDirectory(dir);
        var name = $"logo-{DateTime.Now:yyyyMMddHHmmss}{ext}";
        await using (var fs = System.IO.File.Create(System.IO.Path.Combine(dir, name))) await logo.CopyToAsync(fs);
        var old = School.LogoPath;
        if (await Try(() => Db.Exec("dbo.usp_School_SetLogo", new { LogoPath = "/uploads/logo/" + name }), "Logo updated")) RemoveLogo(old);
        return Redirect("/Admin/Settings");
    }

    /// <summary>Goes back to the built-in logo.</summary>
    public async Task<IActionResult> OnPostLogoResetAsync()
    {
        var old = School.LogoPath;
        if (await Try(() => Db.Exec("dbo.usp_School_SetLogo", new { LogoPath = (string?)null }), "Default logo restored")) RemoveLogo(old);
        return Redirect("/Admin/Settings");
    }

    void RemoveLogo(string? path)
    {
        if (string.IsNullOrEmpty(path) || !path.StartsWith("/uploads/logo/")) return;
        var full = System.IO.Path.Combine(env.WebRootPath, "uploads", "logo", System.IO.Path.GetFileName(path));
        if (System.IO.File.Exists(full)) System.IO.File.Delete(full);
    }

    public async Task<IActionResult> OnPostAsync(School s)
    {
        await Try(() => Db.Exec("dbo.usp_School_Update", new { s.Name, s.ShortName, s.Address, s.Phone, s.Email, s.EIIN, s.ReceiptFooter }), "School profile saved");
        return Redirect("/Admin/Settings");
    }
}
