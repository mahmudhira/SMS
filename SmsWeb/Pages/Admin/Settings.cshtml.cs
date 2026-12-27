using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin;

[Authorize(Roles = Roles.Admin)]
public class SettingsModel(Db db) : AppPage(db)
{
    public void OnGet() { }
    public async Task<IActionResult> OnPostAsync(School s)
    {
        await Try(() => Db.Exec("dbo.usp_School_Update", new { s.Name, s.ShortName, s.Address, s.Phone, s.Email, s.EIIN, s.ReceiptFooter }), "School profile saved");
        return Redirect("/Admin/Settings");
    }
}
