using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin;

[Authorize(Roles = Roles.Office)]
public class StaffModel(Db db) : AppPage(db)
{
    public List<StaffRow> Rows { get; set; } = [];
    public Dictionary<string, List<SalaryRevision>> Revisions { get; set; } = [];

    public async Task OnGetAsync()
    {
        Rows = await Db.List<StaffRow>("dbo.usp_Staff_List");
        foreach (var s in Rows) Revisions[s.StaffId] = await Db.List<SalaryRevision>("dbo.usp_StaffSalary_List", new { s.StaffId });
    }

    /// <summary>New salary from a date (increment, promotion). Months already paid keep what was paid.</summary>
    public async Task<IActionResult> OnPostRevisionAsync(string staffId, decimal amount, DateTime effectiveDate, string? note)
    {
        await Try(() => Db.Exec("dbo.usp_StaffSalary_Add", new { StaffId = staffId, Amount = amount, EffectiveDate = effectiveDate, Note = note, By = UserName }), $"Salary of {staffId} set to {Fmt.Money(amount)} from {Fmt.Date(effectiveDate)}");
        return Redirect("/Admin/Staff");
    }

    public async Task<IActionResult> OnPostDeleteRevisionAsync(int id)
    {
        await Try(() => Db.Exec("dbo.usp_StaffSalary_Delete", new { StaffSalaryId = id }), "Salary revision removed");
        return Redirect("/Admin/Staff");
    }

    public async Task<IActionResult> OnPostAsync(StaffRow s, string? classTeacher)
    {
        int? cls = null; string? sec = null;
        if (!string.IsNullOrEmpty(classTeacher)) { var p = classTeacher.Split('|'); cls = int.Parse(p[0]); sec = p[1]; }
        await Try(() => Db.Exec("dbo.usp_Staff_Save", new
        {
            StaffId = string.IsNullOrEmpty(s.StaffId) ? null : s.StaffId, s.Name, s.Designation, s.Gender, s.Phone, s.Email, s.Subject, s.JoinDate, s.Salary,
            ClassTeacherClassId = cls, ClassTeacherSection = sec, s.Status
        }), string.IsNullOrEmpty(s.StaffId) ? "Staff added" : "Staff updated");
        return Redirect("/Admin/Staff");
    }
}
