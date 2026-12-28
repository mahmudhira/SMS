using SmsWeb.Data;

namespace SmsWeb.Pages.Student;

public class RoutineModel(Db db) : StudentPage(db)
{
    public RoutineGrid Grid { get; set; } = new();

    public async Task OnGetAsync()
    {
        await LoadMe();
        Grid.Periods = await Db.List<RoutinePeriod>("dbo.usp_Period_List", new { Me.ShiftId });
        Grid.Slots = await Db.List<RoutineSlot>("dbo.usp_Routine_Class", new { Me.ClassId, Me.Section, Me.ShiftId });
        Grid.Title = $"Class Routine · {Me.ClassName} – Section {Me.Section}" + (MultiShift ? $" · {Me.ShiftName} shift" : "");
        Grid.Sub = $"{Me.Name} ({Me.StudentId}) · Session {Me.SessionYear}";
    }
}
