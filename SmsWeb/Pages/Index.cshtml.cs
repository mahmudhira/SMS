using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;

namespace SmsWeb.Pages;

/// <summary>The site root opens the admin login (or the dashboard when already signed in).</summary>
public class IndexModel : PageModel
{
    public IActionResult OnGet() => User.Identity?.IsAuthenticated == true ? Redirect("/Admin") : Redirect("/Account/Login");
}
