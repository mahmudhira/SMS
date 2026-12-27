using SmsWeb.Data;
using SmsWeb.Services;

namespace SmsWeb.Pages.Student;

/// <summary>Base for student-portal pages: loads the signed-in student.</summary>
public abstract class StudentPage(Db db) : AppPage(db)
{
    public SmsWeb.Data.Student Me { get; set; } = new();
    /// <summary>Class and session the shown results belong to (the previous session right after a promotion).</summary>
    public StudentYear? ResultYear { get; set; }
    protected async Task LoadMe() => Me = await Db.One<SmsWeb.Data.Student>("dbo.usp_Student_Get", new { StudentId = UserId }) ?? new();

    /// <summary>The student's result in every published term of the latest session that has any.</summary>
    protected async Task<List<(Term T, StudentResult R)>> PublishedResults(ResultService rs)
    {
        foreach (var y in await Db.List<StudentYear>("dbo.usp_Student_Years", new { Me.StudentId }))
        {
            var list = new List<(Term, StudentResult)>();
            foreach (var t in (await Db.List<Term>("dbo.usp_Term_List", new { Year = y.SessionYear })).Where(t => t.IsPublished && t.HeldFor(y.ClassId)))
            {
                var r = (await rs.ForClass(t.TermId, y.ClassId)).Rows.FirstOrDefault(x => x.Student.StudentId == Me.StudentId);
                if (r != null) list.Add((t, r));
            }
            if (list.Count > 0) { ResultYear = y; return list; }
        }
        return [];
    }
}
