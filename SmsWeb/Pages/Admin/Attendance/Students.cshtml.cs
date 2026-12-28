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
    [BindProperty(SupportsGet = true)] public int? ShiftId { get; set; }
    public AttSheetHeader Head { get; set; } = new();
    public List<StudentAttRow> Rows { get; set; } = [];
    public List<AttOverviewRow> Overview { get; set; } = [];
    /// <summary>Class-sections the user may take: all for the office, the own class for a teacher.</summary>
    public List<(int ClassId, string Section, int ShiftId, string Label)> Allowed { get; set; } = [];
    public string Current => Allowed.FirstOrDefault(a => a.ClassId == ClassId && a.Section == Section && a.ShiftId == ShiftId).Label ?? "";

    async Task Scope()
    {
        Date ??= DateTime.Today;
        if (Date > DateTime.Today) Date = DateTime.Today;
        if (IsTeacher)
        {
            if (StaffId != null)
                foreach (var c in await Db.List<TeacherClass>("dbo.usp_Teacher_Classes", new { StaffId })) Allowed.Add((c.ClassId, c.Section, c.ShiftId, c.Label));
        }
        else
            foreach (var sh in Shifts) foreach (var c in Classes) foreach (var sec in SectionNames) Allowed.Add((c.ClassId, sec, sh.ShiftId, Week.Group(c.Name, sec, sh.Name)));
        if (Allowed.Count == 0) return;
        if (!IsTeacher && ShiftId == null) ShiftId = Allowed[0].ShiftId;
        if (ClassId == null || !Allowed.Any(a => a.ClassId == ClassId && a.Section == Section && a.ShiftId == ShiftId))
        {
            var a = Allowed.FirstOrDefault(a => a.ClassId == ClassId && a.Section == Section);
            if (a.Label == null) a = Allowed[0];
            (ClassId, Section, ShiftId) = (a.ClassId, a.Section, a.ShiftId);
        }
    }

    public async Task OnGetAsync()
    {
        await Scope();
        if (Allowed.Count == 0) return;
        (Head, Rows) = await Db.Multi("dbo.usp_StudentAtt_Sheet", new { AttDate = Date, ClassId, Section, ShiftId }, async g => (await g.ReadFirstAsync<AttSheetHeader>(), (await g.ReadAsync<StudentAttRow>()).ToList()));
        if (!IsTeacher) Overview = await Db.List<AttOverviewRow>("dbo.usp_StudentAtt_Overview", new { AttDate = Date });
    }

    public async Task<IActionResult> OnPostAsync()
    {
        var (cls, sec, sh) = (ClassId, Section, ShiftId);       // as posted, before Scope() picks a default
        await Scope();
        if (!Allowed.Any(a => a.ClassId == cls && a.Section == sec && a.ShiftId == sh)) return Forbid(Auth.Staff);
        var rows = Request.Form.Keys.Where(k => k.StartsWith("a-")).Select(k => (k[2..], Request.Form[k].ToString(), (TimeSpan?)null)).Where(r => r.Item2.Length == 1).ToList();
        if (rows.Count == 0) { Flash("Mark at least one student", "error"); return Redirect(Here()); }
        await Try(async () =>
        {
            var c = await Db.One<dynamic>("dbo.usp_StudentAtt_Save", new { AttDate = Date, ClassId, Section, ShiftId, Rows = Data.Db.AttList(rows), By = UserName });
            Flash($"Attendance saved · Present {c?.P ?? 0} · Late {c?.L ?? 0} · Absent {c?.A ?? 0} · Leave {c?.V ?? 0}");
        });
        return Redirect(Here());
    }

    string Here() => $"/Admin/Attendance/Students?date={Date:yyyy-MM-dd}&classId={ClassId}&section={Section}&shiftId={ShiftId}";
}
