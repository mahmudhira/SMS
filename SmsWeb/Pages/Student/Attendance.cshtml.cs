using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Student;

public class AttendanceModel(Db db) : StudentPage(db)
{
    [BindProperty(SupportsGet = true)] public int? Y { get; set; }
    [BindProperty(SupportsGet = true)] public int? M { get; set; }
    public List<AttDay> Days { get; set; } = [];
    public List<Holiday> Holidays { get; set; } = [];
    public AttSummaryRow? Session { get; set; }

    public async Task OnGetAsync()
    {
        await LoadMe();
        Y ??= DateTime.Today.Year; M ??= DateTime.Today.Month;
        if (M < 1) { M = 12; Y--; } else if (M > 12) { M = 1; Y++; }
        (Days, Holidays) = await Db.Multi("dbo.usp_StudentAtt_Month", new { Me.StudentId, Year = Y, Month = M }, async g => ((await g.ReadAsync<AttDay>()).ToList(), (await g.ReadAsync<Holiday>()).ToList()));
        Session = (await Db.List<AttSummaryRow>("dbo.usp_Report_StudentAtt", new { From = new DateTime(School.CurrentYear, 1, 1), To = DateTime.Today, Me.StudentId })).FirstOrDefault();
    }
}
