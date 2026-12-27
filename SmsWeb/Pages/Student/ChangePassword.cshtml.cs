using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;
using SmsWeb.Pages.Account;

namespace SmsWeb.Pages.Student;

public class ChangePasswordModel(Db db) : AppPage(db)
{
    [BindProperty] public PasswordForm Form { get; set; } = new();
    public void OnGet() { }
    public async Task<IActionResult> OnPostAsync()
    {
        if (!Form.Validate(out var err)) { Flash(err, "error"); return Page(); }
        var r = await Db.One<int>("dbo.usp_Auth_ChangePassword", new { Kind = "student", Id = UserId, OldPassword = Form.Current, NewPassword = Form.New });
        if (r == 0) { Flash("The current password is wrong.", "error"); return Page(); }
        Flash("Password changed");
        return Redirect("/Student");
    }
}
