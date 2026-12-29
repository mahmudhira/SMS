using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin.Routine;

/// <summary>Class routine: weekly timetable of each class-section and shift, a teacher-wise view, school days, shifts and their periods.</summary>
[Authorize(Roles = Roles.Office)]
public class IndexModel(Db db) : AppPage(db)
{
    [BindProperty(SupportsGet = true)] public string Tab { get; set; } = "class";
    [BindProperty(SupportsGet = true)] public int ClassId { get; set; }
    [BindProperty(SupportsGet = true)] public string Section { get; set; } = "A";
    [BindProperty(SupportsGet = true)] public int ShiftId { get; set; }
    [BindProperty(SupportsGet = true, Name = "teacher")] public string? StaffId2 { get; set; }

    public List<Shift> AllShifts { get; set; } = [];
    public List<RoutinePeriod> Periods { get; set; } = [];
    public List<RoutinePeriod> AllPeriods { get; set; } = [];
    public List<RoutineSlot> Slots { get; set; } = [];
    public List<SubjectRow> Subjects { get; set; } = [];
    public List<StaffRow> Teachers { get; set; } = [];
    public List<RoutineOverview> Overview { get; set; } = [];
    /// <summary>Cells where a teacher is already busy elsewhere at an overlapping time: key "staffId|day|periodId" → "Class 6-A (Day)".</summary>
    public Dictionary<string, string> Busy { get; set; } = [];
    public Dictionary<string, int> Load { get; set; } = [];
    public List<RoutineGrid> TeacherGrids { get; set; } = [];
    public StaffRow? Teacher { get; set; }
    public string ClassLabel => Week.Group(Classes.FirstOrDefault(c => c.ClassId == ClassId)?.Name ?? "", Section, ShiftName(ShiftId));

    IActionResult Home(string tab) => Redirect($"/Admin/Routine?tab={tab}&classId={ClassId}&section={Section}&shiftId={ShiftId}&teacher={StaffId2}");

    void Defaults()
    {
        if (!Shifts.Any(s => s.ShiftId == ShiftId)) ShiftId = Shifts.First().ShiftId;
        if (!Classes.Any(c => c.ClassId == ClassId)) ClassId = Classes.First().ClassId;
        if (!IsSection(Section)) Section = SectionNames.FirstOrDefault() ?? "A";
    }

    public async Task OnGetAsync()
    {
        if (Tab is not ("class" or "teacher" or "period")) Tab = "class";
        Defaults();
        AllShifts = await Db.List<Shift>("dbo.usp_Shift_List");
        AllPeriods = await Db.List<RoutinePeriod>("dbo.usp_Period_List");
        Periods = AllPeriods.Where(p => p.ShiftId == ShiftId).ToList();
        Teachers = (await Db.List<StaffRow>("dbo.usp_Staff_List")).Where(t => t.Status == "Active" && StaffRow.Academic(t.Designation)).ToList();
        Overview = await Db.List<RoutineOverview>("dbo.usp_Routine_Overview", new { ShiftId });
        Subjects = await Db.List<SubjectRow>("dbo.usp_Subject_List", new { ClassId });
        Slots = await Db.List<RoutineSlot>("dbo.usp_Routine_Class", new { ClassId, Section, ShiftId });
        if (!Teachers.Any(t => t.StaffId == StaffId2)) StaffId2 = Teachers.FirstOrDefault()?.StaffId;
        var teaching = Periods.Where(p => !p.IsBreak).ToList();
        foreach (var t in Teachers)
        {
            var week = await Db.List<RoutineSlot>("dbo.usp_Routine_Teacher", new { t.StaffId });
            Load[t.StaffId] = week.Count;
            foreach (var w in week.Where(w => !(w.ClassId == ClassId && w.Section == Section && w.ShiftId == ShiftId)))
                foreach (var p in teaching.Where(p => w.StartTime < p.EndTime && w.EndTime > p.StartTime))
                    Busy[$"{t.StaffId}|{w.DayNo}|{p.PeriodId}"] = w.Group;
            if (t.StaffId == StaffId2) { Teacher = t; TeacherGrids = Grids(AllPeriods, week, Shifts, t.Name); }
        }
    }

    /// <summary>One grid per shift the teacher works in (every shift when there is just one or none yet).</summary>
    public static List<RoutineGrid> Grids(List<RoutinePeriod> periods, List<RoutineSlot> week, List<Shift> shifts, string name)
    {
        var used = shifts.Where(s => week.Any(w => w.ShiftId == s.ShiftId)).ToList();
        if (used.Count == 0) used = shifts.Take(1).ToList();
        return used.Select(s => new RoutineGrid
        {
            Periods = periods.Where(p => p.ShiftId == s.ShiftId).ToList(), Slots = week.Where(w => w.ShiftId == s.ShiftId).ToList(), TeacherView = true,
            Title = $"Class Routine · {name}", Sub = (shifts.Count > 1 ? s.Name + " shift · " : "") + $"{week.Count(w => w.ShiftId == s.ShiftId)} periods a week",
            Heading = shifts.Count > 1 ? s.Name + " shift" : null
        }).ToList();
    }

    /// <summary>Saves the whole week of the class-section in the shift. Each cell posts day, period, subject, teacher and room.</summary>
    public async Task<IActionResult> OnPostSaveAsync(int[] d, int[] p, string?[] sub, string?[] t, string?[] room)
    {
        Defaults();
        if (d.Length != p.Length || d.Length != sub.Length || d.Length != t.Length || d.Length != room.Length) { Flash("Invalid routine data", "error"); return Home("class"); }
        var rows = new List<RoutineSlot>();
        for (int i = 0; i < d.Length; i++)
        {
            int? s = int.TryParse(sub[i], out var x) ? x : null;
            var teacher = string.IsNullOrWhiteSpace(t[i]) ? null : t[i];
            if (s == null && teacher == null) continue;
            rows.Add(new RoutineSlot { DayNo = d[i], PeriodId = p[i], SubjectId = s, TeacherStaffId = teacher, Room = string.IsNullOrWhiteSpace(room[i]) ? null : room[i]!.Trim() });
        }
        await Try(() => Db.Exec("dbo.usp_Routine_Save", new { ClassId, Section, ShiftId, Slots = Data.Db.RoutineSlotList(rows) }), $"Routine of {ClassLabel} saved · {rows.Count} periods");
        return Home("class");
    }

    public async Task<IActionResult> OnPostClearAsync()
    {
        Defaults();
        await Try(() => Db.Exec("dbo.usp_Routine_Save", new { ClassId, Section, ShiftId, Slots = Data.Db.RoutineSlotList([]) }), $"Routine of {ClassLabel} cleared");
        return Home("class");
    }

    /// <summary>Copies subjects and rooms from the other section of the same class and shift; teachers are kept only where they are free.</summary>
    public async Task<IActionResult> OnPostCopySectionAsync(string? from)
    {
        Defaults();
        if (!IsSection(from) || from == Section) { Flash("Choose the section to copy from", "error"); return Home("class"); }
        var src = await Db.List<RoutineSlot>("dbo.usp_Routine_Class", new { ClassId, Section = from, ShiftId });
        if (src.Count == 0) { Flash($"Section {from} has no routine to copy", "error"); return Home("class"); }
        var periods = (await Db.List<RoutinePeriod>("dbo.usp_Period_List", new { ShiftId })).ToDictionary(x => x.PeriodId);
        var busy = new HashSet<string>();
        foreach (var tid in src.Where(s => s.TeacherStaffId != null).Select(s => s.TeacherStaffId!).Distinct())
            foreach (var w in await Db.List<RoutineSlot>("dbo.usp_Routine_Teacher", new { StaffId = tid }))
                if (!(w.ClassId == ClassId && w.Section == Section && w.ShiftId == ShiftId))
                    foreach (var pp in periods.Values.Where(pp => w.StartTime < pp.EndTime && w.EndTime > pp.StartTime)) busy.Add($"{tid}|{w.DayNo}|{pp.PeriodId}");
        int dropped = 0;
        var rows = src.Select(s =>
        {
            var keep = s.TeacherStaffId != null && !busy.Contains($"{s.TeacherStaffId}|{s.DayNo}|{s.PeriodId}");
            if (s.TeacherStaffId != null && !keep) dropped++;
            return new RoutineSlot { DayNo = s.DayNo, PeriodId = s.PeriodId, SubjectId = s.SubjectId, TeacherStaffId = keep ? s.TeacherStaffId : null, Room = s.Room };
        }).ToList();
        await Try(() => Db.Exec("dbo.usp_Routine_Save", new { ClassId, Section, ShiftId, Slots = Data.Db.RoutineSlotList(rows) }),
            $"Copied {rows.Count} periods from section {from}" + (dropped > 0 ? $" · {dropped} teacher(s) left empty (busy in section {from})" : ""));
        return Home("class");
    }

    /* ---------- school days, shifts and periods ---------- */
    public async Task<IActionResult> OnPostDaysAsync(int[] days)
    {
        Defaults();
        await Try(() => Db.Exec("dbo.usp_School_SetDays", new { SchoolDays = string.Join(",", days) }), "School days saved");
        return Home("period");
    }

    public async Task<IActionResult> OnPostShiftAsync(int? id, string? name, bool isActive)
    {
        Defaults();
        await Try(() => Db.Exec("dbo.usp_Shift_Save", new { ShiftId = id, Name = name ?? "", IsActive = isActive }), id == null ? "Shift added" : "Shift updated");
        return Home("period");
    }

    public async Task<IActionResult> OnPostShiftDeleteAsync(int id)
    {
        Defaults();
        if (await Try(() => Db.Exec("dbo.usp_Shift_Delete", new { ShiftId = id }), "Shift removed") && ShiftId == id) ShiftId = 0;
        return Home("period");
    }

    public async Task<IActionResult> OnPostPeriodAsync(int? periodId, string? label, TimeSpan? start, TimeSpan? end, bool isBreak)
    {
        Defaults();
        if (start == null || end == null) { Flash("Enter the start and end time", "error"); return Home("period"); }
        await Try(() => Db.Exec("dbo.usp_Period_Save", new { PeriodId = periodId, Label = label ?? "", StartTime = start, EndTime = end, IsBreak = isBreak, ShiftId }),
            periodId == null ? "Period added" : "Period updated");
        return Home("period");
    }

    public async Task<IActionResult> OnPostPeriodDeleteAsync(int periodId)
    {
        Defaults();
        await Try(() => Db.Exec("dbo.usp_Period_Delete", new { PeriodId = periodId }), "Period removed");
        return Home("period");
    }

    /// <summary>Copies the periods of another shift into this (empty) shift, moved to a new start time.</summary>
    public async Task<IActionResult> OnPostCopyPeriodsAsync(int fromShift, TimeSpan? start)
    {
        Defaults();
        var mine = await Db.List<RoutinePeriod>("dbo.usp_Period_List", new { ShiftId });
        var src = await Db.List<RoutinePeriod>("dbo.usp_Period_List", new { ShiftId = fromShift });
        if (mine.Count > 0) { Flash("This shift already has periods", "error"); return Home("period"); }
        if (src.Count == 0) { Flash("That shift has no periods", "error"); return Home("period"); }
        var shift = (start ?? src[0].StartTime) - src[0].StartTime;
        if (src[^1].EndTime + shift >= TimeSpan.FromDays(1) || src[0].StartTime + shift < TimeSpan.Zero) { Flash("The periods would go past midnight", "error"); return Home("period"); }
        foreach (var p in src)
            await Db.Exec("dbo.usp_Period_Save", new { PeriodId = (int?)null, p.Label, StartTime = p.StartTime + shift, EndTime = p.EndTime + shift, p.IsBreak, ShiftId });
        Flash($"{src.Count} periods copied to {ShiftName(ShiftId)} shift");
        return Home("period");
    }
}
