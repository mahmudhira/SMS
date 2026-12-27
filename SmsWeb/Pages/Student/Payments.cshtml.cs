using SmsWeb.Data;

namespace SmsWeb.Pages.Student;

public class PaymentsModel(Db db) : StudentPage(db)
{
    public List<ReceiptHeader> Receipts { get; set; } = [];
    public async Task OnGetAsync() { await LoadMe(); Receipts = await Db.List<ReceiptHeader>("dbo.usp_Receipt_ListByStudent", new { Me.StudentId }); }
}
