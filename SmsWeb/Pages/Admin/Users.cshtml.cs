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

    /// <summary>The menus a user really has: their own list, or every menu of the role when none is set.</summary>
    public static List<MenuItem> MenusOf(UserRow u) =>
        Menu.Parse(u.MenuAccess) is { } keys ? Menu.OfRole(u.Role).Where(m => keys.Contains(m.Key)).ToList() : Menu.OfRole(u.Role).ToList();

    public async Task<IActionResult> OnPostAsync(int? userId, string username, string fullName, string role, string? staffId, string? password, bool isActive, string[]? menus)
    {
        var self = userId != null && username == UserId;
        if (self && !isActive) { Flash("You cannot deactivate your own login", "error"); return Redirect("/Admin/Users"); }

        // a teacher uses the teacher portal menus; for the others keep only menus the role allows
        string? access = null;
        if (role != Roles.Teacher)
        {
            var allowed = Menu.OfRole(role).Select(m => m.Key).ToList();
            var chosen = allowed.Where(k => menus?.Contains(k) == true).ToList();
            if (chosen.Count == 0) { Flash("Give at least one menu", "error"); return Redirect("/Admin/Users"); }
            if (self && !chosen.Contains("users")) { Flash("You cannot remove your own Users & Access menu", "error"); return Redirect("/Admin/Users"); }
            if (chosen.Count < allowed.Count) access = string.Join(',', chosen);
        }

        await Try(() => Db.Exec("dbo.usp_User_Save", new
        {
            UserId = userId, Username = username.Trim(), FullName = fullName.Trim(), Role = role,
            StaffId = string.IsNullOrEmpty(staffId) ? null : staffId, Password = password, IsActive = isActive, MenuAccess = access
        }), userId == null ? "User created" : "User updated");
        return Redirect("/Admin/Users");
    }
}
