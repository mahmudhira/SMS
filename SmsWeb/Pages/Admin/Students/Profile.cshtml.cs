using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin.Students;

[Authorize(Roles = Roles.Fees)]
public class ProfileModel(Db db) : AppPage(db)
{
    public SmsWeb.Data.Student S { get; set; } = new();
    public LedgerSummary Sum { get; set; } = new();
    public List<LedgerLine> Lines { get; set; } = [];
    public List<ReceiptHeader> Receipts { get; set; } = [];
    public List<Term> Terms { get; set; } = [];
    public AttSummaryRow? Att { get; set; }
    public AttSummaryRow? AttMonth { get; set; }
    public StudentMonths Months { get; set; } = new();
    public List<StudentYear> Years { get; set; } = [];
    public List<FeeStructureRow> Structure { get; set; } = [];
    public Dictionary<int, int> DueDays { get; set; } = [];

    public async Task<IActionResult> OnGetAsync(string id)
    {
        var s = await Db.One<SmsWeb.Data.Student>("dbo.usp_Student_Get", new { StudentId = id });
        if (s == null) { Flash($"Student {id} not found", "error"); return Redirect("/Admin/Students"); }
        S = s;
        (Sum, Lines) = await Db.Multi("dbo.usp_Student_Ledger", new { StudentId = id }, async g => (await g.ReadFirstAsync<LedgerSummary>(), (await g.ReadAsync<LedgerLine>()).ToList()));
        Receipts = await Db.List<ReceiptHeader>("dbo.usp_Receipt_ListByStudent", new { StudentId = id });
        Terms = await Db.List<Term>("dbo.usp_Term_List", new { Year = s.SessionYear });
        var today = DateTime.Today;
        Att = (await Db.List<AttSummaryRow>("dbo.usp_Report_StudentAtt", new { From = new DateTime(School.CurrentYear, 1, 1), To = today, StudentId = id })).FirstOrDefault();
        AttMonth = (await Db.List<AttSummaryRow>("dbo.usp_Report_StudentAtt", new { From = new DateTime(today.Year, today.Month, 1), To = today, StudentId = id })).FirstOrDefault();
        Months = await Db.One<StudentMonths>("dbo.usp_Student_PayableMonths", new { StudentId = id }) ?? new();
        Years = await Db.List<StudentYear>("dbo.usp_Student_Years", new { StudentId = id });
        Structure = await Db.List<FeeStructureRow>("dbo.usp_Student_FeeStructure", new { StudentId = id });
        DueDays = (await Db.List<FeeHead>("dbo.usp_FeeHead_List")).ToDictionary(h => h.FeeHeadId, h => h.DueDay);
        return Page();
    }

    public async Task<IActionResult> OnPostStatusAsync(string id, string status, string? reason, string? note)
    {
        if (!User.IsInRole(Roles.Admin) && !User.IsInRole(Roles.Manager)) return Forbid(Auth.Staff);
        await Try(() => Db.Exec("dbo.usp_Student_SetStatus", new { StudentId = id, Status = status, Reason = reason, Note = note }), status == "Active" ? "Student reactivated" : "Student marked inactive");
        return Redirect($"/Admin/Students/Profile?id={id}");
    }

    public async Task<IActionResult> OnPostResetPasswordAsync(string id)
    {
        if (!User.IsInRole(Roles.Admin) && !User.IsInRole(Roles.Manager)) return Forbid(Auth.Staff);
        await Try(() => Db.Exec("dbo.usp_Student_ResetPassword", new { StudentId = id }), "Password reset to 1");
        return Redirect($"/Admin/Students/Profile?id={id}");
    }

    public async Task<IActionResult> OnPostMonthsAsync(string id, bool custom, int[] months)
    {
        if (!User.IsInRole(Roles.Admin) && !User.IsInRole(Roles.Manager)) return Forbid(Auth.Staff);
        await Try(() => Db.Exec("dbo.usp_Student_SetPayableMonths", new { StudentId = id, Custom = custom, Months = Data.Db.MonthList(months) }),
            custom ? "Own payable months saved · charges updated" : "Student follows the class payable months again");
        return Redirect($"/Admin/Students/Profile?id={id}");
    }
}
