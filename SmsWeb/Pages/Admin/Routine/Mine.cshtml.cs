using Microsoft.AspNetCore.Authorization;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin.Routine;

/// <summary>Teacher portal: the signed-in teacher's own weekly routine (a grid per shift).</summary>
[Authorize(Roles = Roles.AllStaff)]
public class MineModel(Db db) : AppPage(db)
{
    public List<RoutineGrid> Grids { get; set; } = [];
    public List<RoutineSlot> Week { get; set; } = [];
    public List<(RoutinePeriod P, RoutineSlot S)> Today { get; set; } = [];

    public async Task OnGetAsync()
    {
        var periods = await Db.List<RoutinePeriod>("dbo.usp_Period_List");
        if (StaffId != null) Week = await Db.List<RoutineSlot>("dbo.usp_Routine_Teacher", new { StaffId });
        Grids = IndexModel.Grids(periods, Week, Shifts, UserName);
        Today = TodayOf(periods, Week);
    }

    /// <summary>Today's classes in time order, across shifts.</summary>
    public static List<(RoutinePeriod P, RoutineSlot S)> TodayOf(List<RoutinePeriod> periods, List<RoutineSlot> week)
    {
        var d = (int)DateTime.Today.DayOfWeek;
        return week.Where(w => w.DayNo == d).Select(w => (P: periods.FirstOrDefault(p => p.PeriodId == w.PeriodId), S: w))
                   .Where(x => x.P != null).Select(x => (x.P!, x.S)).OrderBy(x => x.Item1.StartTime).ToList();
    }
}
