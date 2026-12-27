using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;
using SmsWeb.Services;

namespace SmsWeb.Pages.Student;

public class ResultsModel(Db db, ResultService rs) : StudentPage(db)
{
    public List<Term> AllTerms { get; set; } = [];
    public List<(Term T, StudentResult R)> Published { get; set; } = [];
    [BindProperty(SupportsGet = true)] public string? TermId { get; set; }
    public int ClassSize { get; set; }

    public async Task OnGetAsync()
    {
        await LoadMe();
        AllTerms = await Db.List<Term>("dbo.usp_Term_List", new { Year = Me.SessionYear });
        Published = await PublishedResults(rs);
        ClassSize = Published.Count > 0 ? (await rs.ForClass(Published[0].T.TermId, ResultYear?.ClassId ?? Me.ClassId)).Rows.Count : 0;
        if (string.IsNullOrEmpty(TermId) && Published.Count > 0) TermId = Published[^1].T.TermId.ToString();
    }
}
