using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin.Routine;

/// <summary>Printable routine of one class-section and shift, or of one teacher (a grid per shift).</summary>
[Authorize(Roles = Roles.Office)]
public class PrintModel(Db db) : AppPage(db)
{
    [BindProperty(SupportsGet = true)] public int ClassId { get; set; }
    [BindProperty(SupportsGet = true)] public string Section { get; set; } = "A";
    [BindProperty(SupportsGet = true)] public int ShiftId { get; set; }
    [BindProperty(SupportsGet = true, Name = "teacher")] public string? Teacher { get; set; }
    public List<RoutineGrid> Grids { get; set; } = [];
    public string Title { get; set; } = "";
    public string? Sub { get; set; }
    public string Back { get; set; } = "/Admin/Routine";

    public async Task<IActionResult> OnGetAsync()
    {
        var periods = await Db.List<RoutinePeriod>("dbo.usp_Period_List");
        if (!string.IsNullOrEmpty(Teacher))
        {
            var t = (await Db.List<StaffRow>("dbo.usp_Staff_List")).FirstOrDefault(s => s.StaffId == Teacher);
            if (t == null) return NotFound();
            var week = await Db.List<RoutineSlot>("dbo.usp_Routine_Teacher", new { StaffId = Teacher });
            Grids = IndexModel.Grids(periods, week, Shifts, t.Name);
            Title = $"Class Routine · {t.Name}"; Sub = $"{t.StaffId} · {week.Count} periods a week · Session {School.CurrentYear}";
            Back = $"/Admin/Routine?tab=teacher&teacher={Teacher}";
            return Page();
        }
        var c = Classes.FirstOrDefault(x => x.ClassId == ClassId);
        if (!Shifts.Any(s => s.ShiftId == ShiftId)) ShiftId = Shifts.First().ShiftId;
        if (c == null || !IsSection(Section)) return NotFound();
        Title = $"Class Routine · {c.Name} – Section {Section}"; Sub = (MultiShift ? ShiftName(ShiftId) + " shift · " : "") + $"Session {School.CurrentYear}";
        Grids = [new RoutineGrid { Periods = periods.Where(p => p.ShiftId == ShiftId).ToList(), Slots = await Db.List<RoutineSlot>("dbo.usp_Routine_Class", new { ClassId, Section, ShiftId }), Title = Title, Sub = Sub }];
        Back = $"/Admin/Routine?classId={ClassId}&section={Section}&shiftId={ShiftId}";
        return Page();
    }
}
