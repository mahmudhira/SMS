using SmsWeb.Data;

namespace SmsWeb.Services;

public class ResultLine
{
    public int SubjectId { get; set; }
    public string Code { get; set; } = "";
    public string Name { get; set; } = "";
    public decimal Full { get; set; }
    public decimal Pass { get; set; }
    public decimal? Obtained { get; set; }
    public bool Absent { get; set; }
    public bool Pending => !Absent && Obtained is null;
    public string Grade { get; set; } = "";
    public decimal? Gp { get; set; }
    public string Display => Absent ? "AB" : Obtained is null ? "—" : Obtained.Value.ToString("0.##");
}

public class StudentResult
{
    public ResultStudent Student { get; set; } = new();
    public List<ResultLine> Lines { get; set; } = [];
    public decimal Total { get; set; }
    public decimal Full { get; set; }
    public decimal Pct => Full > 0 ? Total / Full * 100 : 0;
    public int PendingCount { get; set; }
    public int Fails { get; set; }
    public decimal? Gpa { get; set; }
    public string Grade { get; set; } = "";
    public string Status => PendingCount > 0 ? "Incomplete" : Fails > 0 ? "Failed" : "Passed";
    public int? ClassPos { get; set; }
    public int? SecPos { get; set; }
    public string Remark => Status switch
    {
        "Incomplete" => "Result pending",
        "Failed" => "Needs improvement – must work harder",
        _ => Gpa >= 5 ? "Outstanding" : Gpa >= 4 ? "Excellent" : Gpa >= 3.5m ? "Very good" : Gpa >= 3 ? "Good" : Gpa >= 2 ? "Satisfactory" : "Fair"
    };
}

public class ClassResult
{
    public Term Term { get; set; } = new();
    public List<FullMarkRow> Subjects { get; set; } = [];
    public List<StudentResult> Rows { get; set; } = [];
}

/// <summary>GPA-5 grading, as used in Bangladesh. Data comes from usp_Result_Data; grading and merit positions are computed here.</summary>
public class ResultService(Db db)
{
    public static readonly (decimal Min, string Grade, decimal Gp)[] Grades =
        [(80, "A+", 5), (70, "A", 4), (60, "A-", 3.5m), (50, "B", 3), (40, "C", 2), (33, "D", 1), (0, "F", 0)];

    public static (string Grade, decimal Gp) GradeOf(decimal pct) { var g = Grades.First(x => pct >= x.Min); return (g.Grade, g.Gp); }
    public static string GradeOfGpa(decimal gpa) => gpa >= 5 ? "A+" : gpa >= 4 ? "A" : gpa >= 3.5m ? "A-" : gpa >= 3 ? "B" : gpa >= 2 ? "C" : gpa >= 1 ? "D" : "F";

    public async Task<ClassResult> ForClass(int termId, int classId, string? section = null)
    {
        var terms = await db.List<Term>("dbo.usp_Term_List");
        var term = terms.FirstOrDefault(t => t.TermId == termId) ?? throw new InvalidOperationException("Exam term not found.");
        var (students, subjects, marks) = await db.Multi("dbo.usp_Result_Data", new { TermId = termId, ClassId = classId }, async g =>
            ((await g.ReadAsync<ResultStudent>()).ToList(), (await g.ReadAsync<FullMarkRow>()).ToList(), (await g.ReadAsync<MarkRow>()).ToList()));
        var subs = subjects.Where(s => s.FullMarks > 0).ToList();
        var byKey = marks.ToDictionary(m => (m.SubjectId, m.StudentId));

        var rows = students.Select(s =>
        {
            var lines = subs.Select(x =>
            {
                var l = new ResultLine { SubjectId = x.SubjectId, Code = x.Code, Name = x.Name, Full = x.FullMarks, Pass = x.PassMarks };
                if (byKey.TryGetValue((x.SubjectId, s.StudentId), out var m))
                {
                    if (m.IsAbsent) { l.Absent = true; l.Grade = "F"; l.Gp = 0; }
                    else if (m.Marks is decimal v)
                    {
                        l.Obtained = v;
                        var g = v < x.PassMarks ? ("F", 0m) : GradeOf(v / x.FullMarks * 100);
                        l.Grade = g.Item1; l.Gp = g.Item2;
                    }
                }
                return l;
            }).ToList();
            var r = new StudentResult
            {
                Student = s, Lines = lines,
                Total = lines.Sum(l => l.Obtained ?? 0), Full = lines.Sum(l => l.Full),
                PendingCount = lines.Count(l => l.Pending), Fails = lines.Count(l => l.Grade == "F")
            };
            r.Gpa = r.PendingCount > 0 || lines.Count == 0 ? null : r.Fails > 0 ? 0 : Math.Round(lines.Sum(l => l.Gp ?? 0) / lines.Count, 2);
            r.Grade = r.Gpa is null ? "" : GradeOfGpa(r.Gpa.Value);
            return r;
        }).ToList();

        Rank(rows, (r, p) => r.ClassPos = p);
        foreach (var grp in rows.GroupBy(r => r.Student.Section)) Rank(grp, (r, p) => r.SecPos = p);
        if (!string.IsNullOrEmpty(section)) rows = rows.Where(r => r.Student.Section == section).ToList();
        return new ClassResult { Term = term, Subjects = subs, Rows = rows };
    }

    /// <summary>Merit position by GPA, then total marks; equal GPA and total share a position.</summary>
    static void Rank(IEnumerable<StudentResult> list, Action<StudentResult, int> set)
    {
        var ordered = list.Where(r => r.Gpa is not null).OrderByDescending(r => r.Gpa).ThenByDescending(r => r.Total).ToList();
        int pos = 0;
        for (int i = 0; i < ordered.Count; i++)
        {
            var same = i > 0 && ordered[i - 1].Gpa == ordered[i].Gpa && ordered[i - 1].Total == ordered[i].Total;
            if (!same) pos = i + 1;
            set(ordered[i], pos);
        }
    }
}
