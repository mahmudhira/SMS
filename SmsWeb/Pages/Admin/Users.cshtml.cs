using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin;

[Authorize(Roles = Roles.Admin)]
public class UsersModel(Db db) : AppPage(db)
{
    public List<UserRow> Rows { get; set; } = [];
    public List<StaffRow> Staff { get; set; } = [];
    public async Task OnGetAsync()
    {
        Rows = await Db.List<UserRow>("dbo.usp_User_List");
        Staff = (await Db.List<StaffRow>("dbo.usp_Staff_List")).Where(s => s.Status == "Active").ToList();
    }

    public async Task<IActionResult> OnPostAsync(int? userId, string username, string fullName, string role, string? staffId, string? password, bool isActive)
    {
        if (userId != null && username == UserId && !isActive) { Flash("You cannot deactivate your own login", "error"); return Redirect("/Admin/Users"); }
        await Try(() => Db.Exec("dbo.usp_User_Save", new { UserId = userId, Username = username.Trim(), FullName = fullName.Trim(), Role = role, StaffId = string.IsNullOrEmpty(staffId) ? null : staffId, Password = password, IsActive = isActive }),
            userId == null ? "User created" : "User updated");
        return Redirect("/Admin/Users");
    }
}
