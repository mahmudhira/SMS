using System.Security.Claims;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using SmsWeb.Data;

namespace SmsWeb.Pages;

/// <summary>Base for all pages: database access, the school profile, flash messages and the signed-in user.</summary>
public abstract class AppPage(Db db) : PageModel
{
    protected Db Db { get; } = db;
    public School School { get; private set; } = new();
    public List<ClassItem> Classes { get; private set; } = [];
    /// <summary>Active shifts (Morning, Day …). With one shift the shift choices are hidden.</summary>
    public List<Shift> Shifts { get; private set; } = [];
    public bool MultiShift => Shifts.Count > 1;
    /// <summary>Active sections (A, B … or names like Joba, Dolon Chapa) in their order; shared by every class.</summary>
    public List<SectionItem> Sections { get; private set; } = [];
    public List<string> SectionNames => Sections.Select(s => s.Name).ToList();
    public bool IsSection(string? s) => s != null && Sections.Any(x => x.Name == s);
    /// <summary>Position of a section in the list, for sorting.</summary>
    public int SectionOrder(string? s) => Math.Max(0, SectionNames.IndexOf(s ?? ""));
    public string ShiftName(int id) => Shifts.FirstOrDefault(s => s.ShiftId == id)?.Name ?? "";

    public override async Task OnPageHandlerExecutionAsync(Microsoft.AspNetCore.Mvc.Filters.PageHandlerExecutingContext context, Microsoft.AspNetCore.Mvc.Filters.PageHandlerExecutionDelegate next)
    {
        School = await Db.One<School>("dbo.usp_School_Get") ?? new School();
        Classes = await Db.List<ClassItem>("dbo.usp_Class_List");
        Shifts = (await Db.List<Shift>("dbo.usp_Shift_List")).Where(s => s.IsActive).ToList();
        Sections = (await Db.List<SectionItem>("dbo.usp_Section_List")).Where(s => s.IsActive).ToList();
        Week.SetDays(School.SchoolDays);
        Ui.CustomLogo = School.LogoPath;
        Week.MultiShift = Shifts.Count > 1;
        ViewData["School"] = School;
        // staff pages: the user's own menu list (set in Users & Access) limits what they can open
        if (Request.Path.StartsWithSegments("/Admin") && User.FindFirstValue("kind") == "staff")
        {
            var acc = await Db.One<UserRow>("dbo.usp_User_Access", new { Username = UserId });
            if (acc == null || !acc.IsActive)
            {
                await HttpContext.SignOutAsync(Auth.Staff);
                context.Result = Redirect("/Account/Login");
                return;
            }
            var keys = Menu.Parse(acc.MenuAccess);
            HttpContext.Items[Menu.AccessKey] = keys;
            HttpContext.Items[Ui.MyPhotoKey] = acc.PhotoPath;
            var path = Request.Path.Value!.TrimEnd('/');
            if (!Menu.Allows(keys, path, context.HandlerMethod?.Name ?? Request.Query["handler"].ToString()))
            {
                // the dashboard is the home page: send the user to their first menu instead
                var first = Menu.For(User, keys).FirstOrDefault();
                context.Result = path.Equals("/Admin", StringComparison.OrdinalIgnoreCase) && first != null ? Redirect(first.Url) : Redirect("/Account/Denied");
                return;
            }
        }
        if (Request.Path.StartsWithSegments("/Student") && User.FindFirstValue("kind") == "student")
            HttpContext.Items[Ui.MyPhotoKey] = await Db.One<string>("dbo.usp_Student_Photo", new { StudentId = UserId });
        await next();
    }

    public string UserName => User.FindFirstValue(ClaimTypes.Name) ?? "";
    public string UserId => User.FindFirstValue(ClaimTypes.NameIdentifier) ?? "";
    public string? StaffId => User.FindFirstValue("staffId") is { Length: > 0 } s ? s : null;
    public bool IsAdmin => User.IsInRole(Roles.Admin);
    public bool IsTeacher => User.IsInRole(Roles.Teacher);

    /// <summary>Shows a toast after the next redirect.</summary>
    protected void Flash(string message, string icon = "success")
    {
        TempData["msg"] = message;
        TempData["msgIcon"] = icon;
    }

    /// <summary>Runs an action; a business-rule error from a procedure becomes a flash message instead of an error page.</summary>
    protected async Task<bool> Try(Func<Task> action, string? okMessage = null)
    {
        try
        {
            await action();
            if (okMessage != null) Flash(okMessage);
            return true;
        }
        catch (Exception ex) when (Data.Db.UserMessage(ex) is { } msg)
        {
            Flash(msg, "error");
            ModelState.AddModelError("", msg);
            return false;
        }
    }

    /// <summary>Names of an admin-managed list (Settings): waiver reasons or notice categories, in their set order.</summary>
    protected async Task<List<string>> LookupNames(string kind) =>
        (await Db.List<LookupItem>("dbo.usp_Lookup_List", new { Kind = kind })).Select(l => l.Name).ToList();

    protected IActionResult Back() => Redirect(Request.Headers.Referer.FirstOrDefault() is { Length: > 0 } r ? r : Request.Path.ToString());
}
