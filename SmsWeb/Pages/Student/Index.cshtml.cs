using SmsWeb.Data;
using SmsWeb.Services;

namespace SmsWeb.Pages.Student;

public class IndexModel(Db db, ResultService rs) : StudentPage(db)
{
    public LedgerSummary Sum { get; set; } = new();
    public List<LedgerLine> Dues { get; set; } = [];
    public List<ReceiptHeader> Recent { get; set; } = [];
    public (Term T, StudentResult R)? Latest { get; set; }

    public async Task OnGetAsync()
    {
        await LoadMe();
        List<LedgerLine> all;
        (Sum, all) = await Db.Multi("dbo.usp_Student_Ledger", new { Me.StudentId }, async g => (await g.ReadFirstAsync<LedgerSummary>(), (await g.ReadAsync<LedgerLine>()).ToList()));
        Dues = all.Where(l => l.IsDue && !l.IsPaid).ToList();
        Recent = (await Db.List<ReceiptHeader>("dbo.usp_Receipt_ListByStudent", new { Me.StudentId })).Take(5).ToList();
        var res = await PublishedResults(rs);
        if (res.Count > 0) Latest = res[^1];
    }
}
