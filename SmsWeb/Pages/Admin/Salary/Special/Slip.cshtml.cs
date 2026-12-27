using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin.Salary.Special;

/// <summary>Printable special payment slip. Accounts staff see every slip; a staff member sees only their own.</summary>
public class SlipModel(Db db) : AppPage(db)
{
    public SpecialPayment P { get; set; } = new();

    public async Task<IActionResult> OnGetAsync(int id)
    {
        var p = await Db.One<SpecialPayment>("dbo.usp_Special_Get", new { SpecialPaymentId = id });
        if (p == null) return NotFound();
        if (!Roles.Fees.Split(',').Any(User.IsInRole) && p.StaffId != StaffId) return Forbid(Auth.Staff);
        P = p;
        return Page();
    }
}
