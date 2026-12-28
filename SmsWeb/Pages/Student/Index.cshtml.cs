using SmsWeb.Data;
using SmsWeb.Services;

namespace SmsWeb.Pages.Student;

public class IndexModel(Db db, ResultService rs) : StudentPage(db)
{
    public LedgerSummary Sum { get; set; } = new();
    public List<LedgerLine> Dues { get; set; } = [];
    public List<ReceiptHeader> Recent { get; set; } = [];
    public (Term T, StudentResult R)? Latest { get; set; }
    public List<(RoutinePeriod P, RoutineSlot S)> TodayClasses { get; set; } = [];
    public List<Notice> Notices { get; set; } = [];

    public async Task OnGetAsync()
    {
        await LoadMe();
        List<LedgerLine> all;
        (Sum, all) = await Db.Multi("dbo.usp_Student_Ledger", new { Me.StudentId }, async g => (await g.ReadFirstAsync<LedgerSummary>(), (await g.ReadAsync<LedgerLine>()).ToList()));
        Dues = all.Where(l => l.IsDue && !l.IsPaid).ToList();
        Recent = (await Db.List<ReceiptHeader>("dbo.usp_Receipt_ListByStudent", new { Me.StudentId })).Take(5).ToList();
        var res = await PublishedResults(rs);
        if (res.Count > 0) Latest = res[^1];
        var periods = await Db.List<RoutinePeriod>("dbo.usp_Period_List", new { Me.ShiftId });
        var week = await Db.List<RoutineSlot>("dbo.usp_Routine_Class", new { Me.ClassId, Me.Section, Me.ShiftId });
        var day = (int)DateTime.Today.DayOfWeek;
        TodayClasses = periods.Select(p => (p, week.FirstOrDefault(w => w.DayNo == day && w.PeriodId == p.PeriodId))).Where(x => x.Item2 != null).Select(x => (x.p, x.Item2!)).ToList();
        Notices = await Db.List<Notice>("dbo.usp_Notice_List", new { Scope = "Student", Me.ClassId, Top = 5 });
    }
}
