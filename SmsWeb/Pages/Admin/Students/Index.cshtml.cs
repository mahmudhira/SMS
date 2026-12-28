using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin.Students;

[Authorize(Roles = Roles.Fees)]
public class IndexModel(Db db) : AppPage(db)
{
    [BindProperty(SupportsGet = true)] public int? ClassId { get; set; }
    [BindProperty(SupportsGet = true)] public string? Section { get; set; }
    [BindProperty(SupportsGet = true)] public int? CategoryId { get; set; }
    [BindProperty(SupportsGet = true)] public int? ShiftId { get; set; }
    [BindProperty(SupportsGet = true)] public string? Fee { get; set; }
    [BindProperty(SupportsGet = true)] public string? Status { get; set; } = "Active";
    /// <summary>Search text from the top bar (name, ID, father/mother, phone).</summary>
    [BindProperty(SupportsGet = true)] public string? Q { get; set; }
    public List<StudentRow> Rows { get; set; } = [];
    public List<StudentCategory> Categories { get; set; } = [];

    public async Task OnGetAsync()
    {
        Categories = await Db.List<StudentCategory>("dbo.usp_StudentCategory_List");
        Rows = await Db.List<StudentRow>("dbo.usp_Student_List", new
        {
            ClassId, Section = string.IsNullOrEmpty(Section) ? null : Section, CategoryId, ShiftId,
            FeeStatus = Fee is "Due" or "Clear" ? Fee : null,
            Status = string.IsNullOrEmpty(Status) || Status == "All" ? null : Status
        });
        if (!string.IsNullOrWhiteSpace(Q))
        {
            var q = Q.Trim();
            bool Has(string? v) => v != null && v.Contains(q, StringComparison.OrdinalIgnoreCase);
            Rows = Rows.Where(r => Has(r.StudentId) || Has(r.Name) || Has(r.FatherName) || Has(r.MotherName) || Has(r.Phone) || Has(r.Guardian)).ToList();
        }
    }
}
