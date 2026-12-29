using SmsWeb.Data;

namespace SmsWeb.Pages.Shared;

/// <summary>What the apply-for-leave form needs (Pages/Shared/_LeaveApply.cshtml).</summary>
public record LeaveForm(bool Office, List<LeaveType> Types, string PreviewUrl, List<StaffRow>? StaffRows = null, string? StaffId = null, string? MinDate = null, string? CalendarUrl = null)
{
    public List<StaffRow> Staff => StaffRows ?? [];
}

/// <summary>Calendar data (JSON) for the leave calendars and the date picker: school week, holidays and leave in a range.</summary>
public static class LeaveCalendar
{
    public static async Task<object> Load(Db db, string schoolDays, DateTime from, DateTime to, string? staffId)
    {
        if (to < from || (to - from).TotalDays > 120) to = from.AddDays(42);
        var (hol, leaves) = await db.Multi("dbo.usp_Leave_Calendar", new { From = from, To = to, StaffId = string.IsNullOrEmpty(staffId) ? null : staffId },
            async g => ((await g.ReadAsync<Holiday>()).ToList(), (await g.ReadAsync<LeaveRequest>()).ToList()));
        return new
        {
            schoolDays = schoolDays.Split(',', StringSplitOptions.RemoveEmptyEntries).Select(int.Parse),
            today = DateTime.Today.ToString("yyyy-MM-dd"),
            holidays = hol.Select(h => new { date = h.HolidayDate.ToString("yyyy-MM-dd"), title = h.Title, type = h.HolidayType }),
            leaves = leaves.Select(l => new
            {
                id = l.LeaveId, staffId = l.StaffId, name = l.StaffName, designation = l.Designation, type = l.LeaveType, typeId = l.LeaveTypeId, paid = l.IsPaid,
                from = l.FromDate.ToString("yyyy-MM-dd"), to = l.ToDate.ToString("yyyy-MM-dd"), range = l.Range, days = l.Days, reason = l.Reason, status = l.Status,
                self = l.IsSelf, appliedBy = l.AppliedBy
            })
        };
    }
}
