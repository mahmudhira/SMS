using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;

namespace SmsWeb.Pages.Account;

public class LogoutModel : PageModel
{
    public async Task<IActionResult> OnPostAsync() { await HttpContext.SignOutAsync(Auth.Staff); return Redirect("/Account/Login"); }
    public async Task<IActionResult> OnGetAsync() { await HttpContext.SignOutAsync(Auth.Staff); return Redirect("/Account/Login"); }
}
