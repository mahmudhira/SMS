using System.Security.Claims;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Account;

public class LoginModel(Db db) : AppPage(db)
{
    [BindProperty] public string Username { get; set; } = "admin";
    [BindProperty] public string Password { get; set; } = "";
    [BindProperty] public bool Remember { get; set; } = true;
    [BindProperty(SupportsGet = true)] public string? ReturnUrl { get; set; }
    public string? Error { get; set; }

    public void OnGet() { }

    public async Task<IActionResult> OnPostAsync()
    {
        var u = await Db.One<UserRow>("dbo.usp_Auth_UserLogin", new { Username = (Username ?? "").Trim(), Password = Password ?? "" });
        if (u == null) { Error = "Wrong username or password, or the account is inactive."; return Page(); }
        var claims = new List<Claim>
        {
            new(ClaimTypes.NameIdentifier, u.Username), new(ClaimTypes.Name, u.FullName), new(ClaimTypes.Role, u.Role),
            new("staffId", u.StaffId ?? ""), new("kind", "staff")
        };
        await HttpContext.SignInAsync(Auth.Staff, new ClaimsPrincipal(new ClaimsIdentity(claims, Auth.Staff)),
            new AuthenticationProperties { IsPersistent = Remember });
        var home = u.Role == Roles.Teacher ? "/Admin/Exams/Marks" : "/Admin";
        return LocalRedirect(Url.IsLocalUrl(ReturnUrl) && ReturnUrl!.StartsWith("/Admin") ? ReturnUrl : home);
    }
}
