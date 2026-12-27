using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin.Attendance;

/// <summary>Daily student attendance for one class-section. A teacher can take it only for the class they are class teacher of.</summary>
[Authorize(Roles = Roles.Marks)]
public class StudentsModel(Db db) : AppPage(db)
{
    [BindProperty(SupportsGet = true)] public DateTime? Date { get; set; }
    [BindProperty(SupportsGet = true)] public int? ClassId { get; set; }
    [BindProperty(SupportsGet = true)] public string? Section { get; set; }
    public AttSheetHeader Head { get; set; } = new();
    public List<StudentAttRow> Rows { get; set; } = [];
    public List<AttOverviewRow> Overview { get; set; } = [];
    /// <summary>Class-sections the user may take: all for the office, the own class for a teacher.</summary>
    public List<(int ClassId, string Section, string Label)> Allowed { get; set; } = [];

    async Task Scope()
    {
        Date ??= DateTime.Today;
        if (Date > DateTime.Today) Date = DateTime.Today;
        if (IsTeacher)
        {
            var me = (await Db.List<StaffRow>("dbo.usp_Staff_List")).FirstOrDefault(s => s.StaffId == StaffId);
            if (me?.ClassTeacherClassId is int c && me.ClassTeacherSection is { } sec) Allowed.Add((c, sec, $"{me.ClassTeacherClass}-{sec}"));
        }
        else
            foreach (var c in Classes) foreach (var sec in new[] { "A", "B" }) Allowed.Add((c.ClassId, sec, $"{c.Name}-{sec}"));
        if (Allowed.Count == 0) return;
        if (ClassId == null || !Allowed.Any(a => a.ClassId == ClassId && a.Section == Section)) { ClassId = Allowed[0].ClassId; Section = Allowed[0].Section; }
    }

    public async Task OnGetAsync()
    {
        await Scope();
        if (Allowed.Count == 0) return;
        (Head, Rows) = await Db.Multi("dbo.usp_StudentAtt_Sheet", new { AttDate = Date, ClassId, Section }, async g => (await g.ReadFirstAsync<AttSheetHeader>(), (await g.ReadAsync<StudentAttRow>()).ToList()));
        if (!IsTeacher) Overview = await Db.List<AttOverviewRow>("dbo.usp_StudentAtt_Overview", new { AttDate = Date });
    }

    public async Task<IActionResult> OnPostAsync()
    {
        var (cls, sec) = (ClassId, Section);       // as posted, before Scope() picks a default
        await Scope();
        if (!Allowed.Any(a => a.ClassId == cls && a.Section == sec)) return Forbid(Auth.Staff);
        var rows = Request.Form.Keys.Where(k => k.StartsWith("a-")).Select(k => (k[2..], Request.Form[k].ToString(), (TimeSpan?)null)).Where(r => r.Item2.Length == 1).ToList();
        if (rows.Count == 0) { Flash("Mark at least one student", "error"); return Redirect(Here()); }
        await Try(async () =>
        {
            var c = await Db.One<dynamic>("dbo.usp_StudentAtt_Save", new { AttDate = Date, ClassId, Section, Rows = Data.Db.AttList(rows), By = UserName });
            Flash($"Attendance saved · Present {c?.P ?? 0} · Late {c?.L ?? 0} · Absent {c?.A ?? 0} · Leave {c?.V ?? 0}");
        });
        return Redirect(Here());
    }

    string Here() => $"/Admin/Attendance/Students?date={Date:yyyy-MM-dd}&classId={ClassId}&section={Section}";
}
