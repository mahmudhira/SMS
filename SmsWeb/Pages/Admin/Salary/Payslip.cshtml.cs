using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin.Salary;

/// <summary>Printable payslip. Accounts staff see every payslip; a staff member sees only their own.</summary>
public class PayslipModel(Db db) : AppPage(db)
{
    public SalaryPayment P { get; set; } = new();

    public async Task<IActionResult> OnGetAsync(int id)
    {
        var p = await Db.One<SalaryPayment>("dbo.usp_Salary_Get", new { SalaryPaymentId = id });
        if (p == null) return NotFound();
        var accounts = Roles.Fees.Split(',').Any(User.IsInRole);
        if (!accounts && p.StaffId != StaffId) return Forbid(Auth.Staff);
        P = p;
        return Page();
    }
}
