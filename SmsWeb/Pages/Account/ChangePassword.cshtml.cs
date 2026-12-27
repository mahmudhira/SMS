using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Account;

[Authorize(Policy = Auth.Staff)]
public class ChangePasswordModel(Db db) : AppPage(db)
{
    [BindProperty] public PasswordForm Form { get; set; } = new();
    public void OnGet() { }
    public async Task<IActionResult> OnPostAsync()
    {
        if (!Form.Validate(out var err)) { Flash(err, "error"); return Page(); }
        var r = await Db.One<int>("dbo.usp_Auth_ChangePassword", new { Kind = "staff", Id = UserId, OldPassword = Form.Current, NewPassword = Form.New });
        if (r == 0) { Flash("The current password is wrong.", "error"); return Page(); }
        Flash("Password changed");
        return Redirect("/Admin");
    }
}

public class PasswordForm
{
    public string Current { get; set; } = "";
    public string New { get; set; } = "";
    public string Confirm { get; set; } = "";
    public bool Validate(out string error)
    {
        error = New.Length < 6 ? "The new password must have at least 6 characters." : New != Confirm ? "The two new passwords do not match." : "";
        return error == "";
    }
}
