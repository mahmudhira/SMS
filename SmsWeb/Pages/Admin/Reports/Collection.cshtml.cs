using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin.Reports;

[Authorize(Roles = Roles.Fees)]
public class CollectionModel(Db db) : AppPage(db)
{
    [BindProperty(SupportsGet = true)] public DateTime? From { get; set; }
    [BindProperty(SupportsGet = true)] public DateTime? To { get; set; }
    [BindProperty(SupportsGet = true)] public int? ClassId { get; set; }
    [BindProperty(SupportsGet = true)] public string? Channel { get; set; }
    [BindProperty(SupportsGet = true)] public string? Show { get; set; } = "all";
    public List<CollectionRow> Rows { get; set; } = [];

    public async Task OnGetAsync()
    {
        From ??= new DateTime(DateTime.Today.Year, DateTime.Today.Month, 1);
        To ??= DateTime.Today;
        Rows = await Db.List<CollectionRow>("dbo.usp_Report_Collection", new { From, To, ClassId, Channel = string.IsNullOrEmpty(Channel) ? null : Channel, IncludeVoid = Show != "paid" });
        if (Show == "void") Rows = Rows.Where(r => r.IsVoid).ToList();
    }
}
