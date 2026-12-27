using System.Security.Claims;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Student;

public class LoginModel(Db db) : AppPage(db)
{
    [BindProperty] public string StudentId { get; set; } = "";
    [BindProperty] public string Password { get; set; } = "";
    [BindProperty] public bool Remember { get; set; } = true;
    public string? Error { get; set; }

    public void OnGet() { }

    public async Task<IActionResult> OnPostAsync()
    {
        var s = await Db.One<StudentRow>("dbo.usp_Auth_StudentLogin", new { StudentId = (StudentId ?? "").Trim(), Password = Password ?? "" });
        if (s == null) { Error = "Wrong Student ID or password, or the student is inactive."; return Page(); }
        var claims = new List<Claim>
        {
            new(ClaimTypes.NameIdentifier, s.StudentId), new(ClaimTypes.Name, s.Name), new(ClaimTypes.Role, "Student"),
            new("class", s.ClassName + "-" + s.Section), new("kind", "student")
        };
        await HttpContext.SignInAsync(Auth.Student, new ClaimsPrincipal(new ClaimsIdentity(claims, Auth.Student)), new AuthenticationProperties { IsPersistent = Remember });
        return Redirect("/Student");
    }
}
