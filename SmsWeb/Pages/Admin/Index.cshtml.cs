using SmsWeb.Data;

namespace SmsWeb.Pages.Admin;

public class IndexModel(Db db) : AppPage(db)
{
    public DashboardKpi Kpi { get; set; } = new();
    public List<MonthAmount> Months { get; set; } = [];
    public List<RecentReceipt> Recent { get; set; } = [];
    public List<ClassDue> ClassDues { get; set; } = [];
    public List<ChannelAmount> Channels { get; set; } = [];
    public List<SubjectRow> MySubjects { get; set; } = [];
    public Term? OpenTerm { get; set; }
    public DashboardAccounts Acc { get; set; } = new();
    public AttToday MyToday { get; set; } = new();
    public StaffRow? Me { get; set; }
    public List<TeacherClass> MyClasses { get; set; } = [];
    public List<(RoutinePeriod P, RoutineSlot S)> TodayClasses { get; set; } = [];
    public List<Notice> Notices { get; set; } = [];

    public async Task OnGetAsync()
    {
        if (IsTeacher)
        {
            var terms = await Db.List<Term>("dbo.usp_Term_List", new { Year = School.CurrentYear });
            OpenTerm = terms.LastOrDefault(t => t.IsOpen) ?? terms.LastOrDefault();
            MySubjects = await Db.List<SubjectRow>("dbo.usp_Teacher_Subjects", new { StaffId, OpenTerm?.TermId });
            if (StaffId != null)
            {
                MyToday = await Db.Multi("dbo.usp_StaffAtt_Month", new { StaffId, DateTime.Today.Year, DateTime.Today.Month }, async g => { await g.ReadAsync<AttDay>(); await g.ReadAsync<Holiday>(); return await g.ReadFirstAsync<AttToday>(); });
                Me = (await Db.List<StaffRow>("dbo.usp_Staff_List")).FirstOrDefault(s => s.StaffId == StaffId);
                MyClasses = await Db.List<TeacherClass>("dbo.usp_Teacher_Classes", new { StaffId });
                var periods = await Db.List<RoutinePeriod>("dbo.usp_Period_List");
                var week = await Db.List<RoutineSlot>("dbo.usp_Routine_Teacher", new { StaffId });
                TodayClasses = SmsWeb.Pages.Admin.Routine.MineModel.TodayOf(periods, week);
            }
            Acc = await Db.One<DashboardAccounts>("dbo.usp_Dashboard_Accounts") ?? new();
            Notices = await Db.List<Notice>("dbo.usp_Notice_List", new { Scope = "Staff", Top = 4 });
            return;
        }
        (Kpi, Months, Recent, ClassDues, Channels) = await Db.Multi("dbo.usp_Dashboard_Admin", null, async g => (
            await g.ReadFirstAsync<DashboardKpi>(), (await g.ReadAsync<MonthAmount>()).ToList(), (await g.ReadAsync<RecentReceipt>()).ToList(),
            (await g.ReadAsync<ClassDue>()).ToList(), (await g.ReadAsync<ChannelAmount>()).ToList()));
        Acc = await Db.One<DashboardAccounts>("dbo.usp_Dashboard_Accounts") ?? new();
        if (Menu.Can(HttpContext, "leave")) Leave = await Db.One<LeaveStats>("dbo.usp_Leave_Stats");
    }

    /// <summary>Leave waiting for approval / staff on leave today (only for users who manage leave).</summary>
    public LeaveStats? Leave { get; set; }
}
