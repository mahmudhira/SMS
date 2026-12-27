using SmsWeb.Data;

namespace SmsWeb.Pages.Student;

public class FeesModel(Db db) : StudentPage(db)
{
    public LedgerSummary Sum { get; set; } = new();
    public List<LedgerLine> Lines { get; set; } = [];
    public async Task OnGetAsync()
    {
        await LoadMe();
        (Sum, Lines) = await Db.Multi("dbo.usp_Student_Ledger", new { Me.StudentId }, async g => (await g.ReadFirstAsync<LedgerSummary>(), (await g.ReadAsync<LedgerLine>()).ToList()));
    }
}
