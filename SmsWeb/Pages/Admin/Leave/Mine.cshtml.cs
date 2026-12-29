using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin.Leave;

/// <summary>My Leave: a staff member applies for leave, sees the balance and cancels a request that is still waiting.</summary>
[Authorize(Roles = Roles.AllStaff)]
public class MineModel(Db db) : AppPage(db)
{
    [BindProperty(SupportsGet = true)] public int? Year { get; set; }
    public StaffRow? Me { get; set; }
    public List<LeaveRequest> Rows { get; set; } = [];
    public List<LeaveBalance> Balance { get; set; } = [];
    public List<LeaveType> Types { get; set; } = [];

    public async Task OnGetAsync()
    {
        Year ??= DateTime.Today.Year;
        if (StaffId == null) return;
        Me = (await Db.List<StaffRow>("dbo.usp_Staff_List")).FirstOrDefault(s => s.StaffId == StaffId);
        Rows = await Db.List<LeaveRequest>("dbo.usp_Leave_List", new { StaffId, Year });
        Balance = await Db.List<LeaveBalance>("dbo.usp_Leave_Balance", new { Year, StaffId });
        Types = await Db.List<LeaveType>("dbo.usp_LeaveType_List");
    }

    /// <summary>Only for the signed-in staff member's own record.</summary>
    public async Task<IActionResult> OnGetPreviewAsync(int typeId, DateTime from, DateTime to) => StaffId == null ? Forbid(Auth.Staff) :
        new JsonResult(await Db.One<LeavePreview>("dbo.usp_Leave_Preview", new { StaffId, LeaveTypeId = typeId, From = from, To = to }));

    /// <summary>Holidays and the signed-in staff member's own leave between two dates.</summary>
    public async Task<IActionResult> OnGetCalendarAsync(DateTime from, DateTime to) => StaffId == null ? Forbid(Auth.Staff) :
        new JsonResult(await SmsWeb.Pages.Shared.LeaveCalendar.Load(Db, School.SchoolDays, from, to, StaffId));

    public async Task<IActionResult> OnPostApplyAsync(int leaveTypeId, DateTime? from, DateTime? to, string? reason)
    {
        if (StaffId == null) return Forbid(Auth.Staff);
        await Try(() => Db.Exec("dbo.usp_Leave_Apply", new { StaffId, LeaveTypeId = leaveTypeId, From = from, To = to, Reason = reason ?? "", By = UserName, IsSelf = true, Approve = false }),
            "Leave applied – the office will approve it");
        return Redirect("/Admin/Leave/Mine");
    }

    public async Task<IActionResult> OnPostCancelAsync(int id)
    {
        if (StaffId == null) return Forbid(Auth.Staff);
        await Try(() => Db.Exec("dbo.usp_Leave_Action", new { LeaveId = id, Action = "Cancel", By = UserName, OwnStaffId = StaffId }), "Request cancelled");
        return Redirect("/Admin/Leave/Mine");
    }
}
