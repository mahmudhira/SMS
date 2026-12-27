using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages;

/// <summary>Printable money receipt. Staff see any receipt; a signed-in student sees only their own.</summary>
public class ReceiptModel(Db db) : AppPage(db)
{
    public ReceiptHeader R { get; set; } = new();
    public List<ReceiptLine> Lines { get; set; } = [];
    public decimal DueAfter { get; set; }
    public bool IsStaff => User.Identities.Any(i => i.AuthenticationType == Auth.Staff && i.IsAuthenticated);
    public bool CanVoid => IsStaff && User.IsInRole(Roles.Admin);
    [BindProperty(SupportsGet = true)] public string? BackUrl { get; set; }

    public async Task<IActionResult> OnGetAsync(string no)
    {
        var data = await Db.Multi("dbo.usp_Receipt_Get", new { ReceiptNo = no }, async g => (await g.ReadFirstOrDefaultAsync<ReceiptHeader>(), (await g.ReadAsync<ReceiptLine>()).ToList()));
        if (data.Item1 == null) return NotFound();
        R = data.Item1; Lines = data.Item2;
        if (!IsStaff)
        {
            var sid = User.Identities.FirstOrDefault(i => i.AuthenticationType == Auth.Student)?.FindFirst(System.Security.Claims.ClaimTypes.NameIdentifier)?.Value;
            if (sid != R.StudentId) return Forbid(Auth.Student);
        }
        var sum = await Db.Multi("dbo.usp_Student_Ledger", new { R.StudentId }, async g => await g.ReadFirstAsync<LedgerSummary>());
        DueAfter = sum.Due ?? 0;
        return Page();
    }

    public async Task<IActionResult> OnPostVoidAsync(string no, string reason, string? note)
    {
        if (!CanVoid) return Forbid(Auth.Staff);
        var full = string.IsNullOrWhiteSpace(note) ? reason : $"{reason} – {note.Trim()}";
        await Try(() => Db.Exec("dbo.usp_Receipt_Void", new { ReceiptNo = no, Reason = full, VoidBy = UserName }), $"Receipt {no} voided · the fees are due again");
        return Redirect($"/Receipt/{no}");
    }
}
