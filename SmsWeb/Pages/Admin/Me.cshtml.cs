using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin;

/// <summary>A staff member's own page: profile, today's check-in, attendance calendar and payslips.</summary>
public class MeModel(Db db) : AppPage(db)
{
    [BindProperty(SupportsGet = true)] public int? Y { get; set; }
    [BindProperty(SupportsGet = true)] public int? M { get; set; }
    public StaffRow? Me { get; set; }
    public List<AttDay> Days { get; set; } = [];
    public List<Holiday> Holidays { get; set; } = [];
    public AttToday Today { get; set; } = new();
    public List<SalaryPayment> Payslips { get; set; } = [];
    public List<SpecialPayment> Specials { get; set; } = [];
    public List<SalaryRevision> Revisions { get; set; } = [];
    public List<SubjectRow> Subjects { get; set; } = [];
    public List<StaffEducation> Education { get; set; } = [];

    public async Task OnGetAsync()
    {
        if (StaffId == null) return;
        Y ??= DateTime.Today.Year; M ??= DateTime.Today.Month;
        if (M < 1) { M = 12; Y--; } else if (M > 12) { M = 1; Y++; }
        Me = (await Db.List<StaffRow>("dbo.usp_Staff_List")).FirstOrDefault(s => s.StaffId == StaffId);
        (Days, Holidays, Today) = await Db.Multi("dbo.usp_StaffAtt_Month", new { StaffId, Year = Y, Month = M }, async g =>
            ((await g.ReadAsync<AttDay>()).ToList(), (await g.ReadAsync<Holiday>()).ToList(), await g.ReadFirstAsync<AttToday>()));
        Payslips = await Db.List<SalaryPayment>("dbo.usp_Salary_ListByStaff", new { StaffId });
        Specials = await Db.List<SpecialPayment>("dbo.usp_Special_List", new { StaffId });
        Revisions = await Db.List<SalaryRevision>("dbo.usp_StaffSalary_List", new { StaffId });
        Subjects = (await Db.List<SubjectRow>("dbo.usp_Subject_List")).Where(s => s.TeacherStaffId == StaffId).ToList();
        Education = await Db.List<StaffEducation>("dbo.usp_StaffEducation_List", new { StaffId });
    }

    public async Task<IActionResult> OnPostCheckInAsync()
    {
        if (StaffId == null) return Forbid(Auth.Staff);
        await Try(async () =>
        {
            var r = await Db.One<AttDay>("dbo.usp_StaffAtt_CheckIn", new { StaffId, By = UserName });
            Flash(r?.Status == "L" ? $"Checked in at {r.InTime:hh\\:mm} – marked Late (after 08:00)" : $"Checked in at {r?.InTime:hh\\:mm} – Present");
        });
        return Back();
    }
}
