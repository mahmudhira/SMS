using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;

namespace SmsWeb.Pages.Student;

public class LogoutModel : PageModel
{
    public async Task<IActionResult> OnPostAsync() { await HttpContext.SignOutAsync(Auth.Student); return Redirect("/Student/Login"); }
    public async Task<IActionResult> OnGetAsync() { await HttpContext.SignOutAsync(Auth.Student); return Redirect("/Student/Login"); }
}
