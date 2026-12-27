using System.Security.Claims;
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

    public override async Task OnPageHandlerExecutionAsync(Microsoft.AspNetCore.Mvc.Filters.PageHandlerExecutingContext context, Microsoft.AspNetCore.Mvc.Filters.PageHandlerExecutionDelegate next)
    {
        School = await Db.One<School>("dbo.usp_School_Get") ?? new School();
        Classes = await Db.List<ClassItem>("dbo.usp_Class_List");
        ViewData["School"] = School;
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

    protected IActionResult Back() => Redirect(Request.Headers.Referer.FirstOrDefault() is { Length: > 0 } r ? r : Request.Path.ToString());
}
