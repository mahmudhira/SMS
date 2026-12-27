using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin;

[Authorize(Roles = Roles.Fees)]
public class ExpensesModel(Db db) : AppPage(db)
{
    [BindProperty(SupportsGet = true)] public DateTime? From { get; set; }
    [BindProperty(SupportsGet = true)] public DateTime? To { get; set; }
    [BindProperty(SupportsGet = true)] public string? Cat { get; set; }
    [BindProperty(SupportsGet = true)] public string? Type { get; set; }
    [BindProperty(SupportsGet = true)] public bool ShowVoid { get; set; }
    public List<ExpenseRow> Rows { get; set; } = [];
    public List<ExpenseCategory> Categories { get; set; } = [];
    public ExpenseSummary Sum { get; set; } = new();
    public List<string> Remarks { get; set; } = [];
    public static readonly string[] ExpChannels = ["Cash", "Bank", "bKash", "Nagad", "Cheque"];

    public async Task OnGetAsync()
    {
        Categories = await Db.List<ExpenseCategory>("dbo.usp_ExpenseCategory_List");
        // "cat" may be a category name (links from Salary Payment) or an id
        var catId = int.TryParse(Cat, out var c) ? c : Categories.FirstOrDefault(x => x.Name == Cat)?.CategoryId;
        Cat = catId?.ToString();
        From ??= Cat != null ? new DateTime(School.CurrentYear, 1, 1) : new DateTime(DateTime.Today.Year, DateTime.Today.Month, 1);
        To ??= DateTime.Today;
        Rows = await Db.List<ExpenseRow>("dbo.usp_Expense_List", new { From, To, CategoryId = catId, Type = string.IsNullOrEmpty(Type) ? null : Type, IncludeVoid = ShowVoid });
        (Sum, Remarks) = await Db.Multi("dbo.usp_Expense_Summary", null, async g => (await g.ReadFirstAsync<ExpenseSummary>(), (await g.ReadAsync<string>()).ToList()));
    }

    public async Task<IActionResult> OnPostSaveAsync(string? expenseId, DateTime expenseDate, int categoryId, decimal amount, string remarks, string channel, string? voucher)
    {
        string? id = null;
        if (await Try(async () => id = await Db.One<string>("dbo.usp_Expense_Save", new { ExpenseId = string.IsNullOrEmpty(expenseId) ? null : expenseId, ExpenseDate = expenseDate, CategoryId = categoryId, Amount = amount, Remarks = remarks, Channel = channel, Voucher = voucher, By = UserName })))
            Flash(string.IsNullOrEmpty(expenseId) ? $"{Fmt.Money(amount)} saved ({id})" : "Expense updated");
        return Back();
    }

    public async Task<IActionResult> OnPostCategoryAsync(string name)
    {
        await Try(() => Db.Exec("dbo.usp_ExpenseCategory_Save", new { Name = name }), $"Category \"{name}\" added");
        return Back();
    }

    public async Task<IActionResult> OnPostVoidAsync(string id, string reason, string? note)
    {
        if (!IsAdmin) return Forbid(Auth.Staff);
        await Try(() => Db.Exec("dbo.usp_Expense_Void", new { ExpenseId = id, Reason = string.IsNullOrWhiteSpace(note) ? reason : $"{reason} - {note}", By = UserName }), $"{id} voided");
        return Back();
    }
}
