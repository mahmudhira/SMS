using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin.Leave;

/// <summary>Leave management (office): requests to approve / reject, leave entered for any staff member, yearly balances and leave types.</summary>
[Authorize(Roles = Roles.Office)]
public class IndexModel(Db db) : AppPage(db)
{
    public static readonly string[] Statuses = ["Pending", "Approved", "Rejected", "Cancelled"];
    [BindProperty(SupportsGet = true)] public string? Status { get; set; }
    [BindProperty(SupportsGet = true)] public string? Staff { get; set; }
    [BindProperty(SupportsGet = true)] public int? Year { get; set; }
    [BindProperty(SupportsGet = true)] public string? Tab { get; set; }

    public LeaveStats Stats { get; set; } = new();
    public List<LeaveRequest> Rows { get; set; } = [];
    public List<LeaveBalance> Balance { get; set; } = [];
    public List<LeaveType> Types { get; set; } = [];
    public List<StaffRow> StaffList { get; set; } = [];

    public async Task OnGetAsync()
    {
        Year ??= DateTime.Today.Year;
        if (Status != null && !Statuses.Contains(Status)) Status = null;
        Stats = await Db.One<LeaveStats>("dbo.usp_Leave_Stats") ?? new();
        Rows = await Db.List<LeaveRequest>("dbo.usp_Leave_List", new { StaffId = string.IsNullOrEmpty(Staff) ? null : Staff, Status, Year });
        Balance = await Db.List<LeaveBalance>("dbo.usp_Leave_Balance", new { Year });
        Types = await Db.List<LeaveType>("dbo.usp_LeaveType_List");
        StaffList = (await Db.List<StaffRow>("dbo.usp_Staff_List")).Where(s => s.Status == "Active").ToList();
    }

    /// <summary>Days in the range and the staff member's balance of that leave type (shown while filling the form).</summary>
    public async Task<IActionResult> OnGetPreviewAsync(string staffId, int typeId, DateTime from, DateTime to) =>
        new JsonResult(await Db.One<LeavePreview>("dbo.usp_Leave_Preview", new { StaffId = staffId, LeaveTypeId = typeId, From = from, To = to }));

    /// <summary>Holidays and leave between two dates for the calendar tab and the date picker (one staff member or all).</summary>
    public async Task<IActionResult> OnGetCalendarAsync(DateTime from, DateTime to, string? staffId) =>
        new JsonResult(await SmsWeb.Pages.Shared.LeaveCalendar.Load(Db, School.SchoolDays, from, to, staffId));

    public async Task<IActionResult> OnPostApplyAsync(string staffId, int leaveTypeId, DateTime? from, DateTime? to, string? reason, bool approve)
    {
        await Try(() => Db.Exec("dbo.usp_Leave_Apply", new { StaffId = staffId, LeaveTypeId = leaveTypeId, From = from, To = to, Reason = reason ?? "", By = UserName, IsSelf = false, Approve = approve }),
            approve ? "Leave entered and approved" : "Leave applied – waiting for approval");
        return Back();
    }

    public async Task<IActionResult> OnPostActionAsync(int id, string act, string? note)
    {
        await Try(() => Db.Exec("dbo.usp_Leave_Action", new { LeaveId = id, Action = act, Note = note, By = UserName }),
            act switch { "Approve" => "Leave approved – marked in staff attendance", "Reject" => "Leave rejected", _ => "Leave cancelled" });
        return Back();
    }

    public async Task<IActionResult> OnPostTypeAsync(int? id, string? name, int daysPerYear, bool isPaid, bool isActive)
    {
        await Try(() => Db.Exec("dbo.usp_LeaveType_Save", new { LeaveTypeId = id, Name = name ?? "", DaysPerYear = daysPerYear, IsPaid = isPaid, IsActive = isActive }),
            id == null ? "Leave type added" : "Leave type updated");
        return Redirect("/Admin/Leave?tab=types");
    }

    public async Task<IActionResult> OnPostTypeDeleteAsync(int id)
    {
        await Try(() => Db.Exec("dbo.usp_LeaveType_Delete", new { LeaveTypeId = id }), "Leave type removed");
        return Redirect("/Admin/Leave?tab=types");
    }
}
