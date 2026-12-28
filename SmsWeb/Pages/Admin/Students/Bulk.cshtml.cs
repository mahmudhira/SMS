using System.Globalization;
using System.Text.Json;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin.Students;

/// <summary>Bulk admission (template student-bulk.html): download template → upload → preview & validate → done.
/// The browser reads and checks the sheet; every row is checked again here and saved through usp_Student_Save.</summary>
[Authorize(Roles = Roles.Office)]
public class BulkModel(Db db) : AppPage(db)
{
    public record Line(int Row, string State, string? StudentId, string Name, string Message);
    public record Created(string StudentId, string Name, string ClassName, string Section, int Session, int Roll, string Category, string? Phone, string Password,
        string? FatherName, string Months, int MonthCount, decimal YearTotal, decimal DueNow, bool Advance);

    public List<Line> Results { get; set; } = [];
    public List<Created> Added { get; set; } = [];
    public List<StudentCategory> Categories { get; set; } = [];
    public List<EditModel.PickRow> Existing { get; set; } = [];
    public string? SourceFile { get; set; }
    public int Session { get; set; }
    public static readonly string[] Genders = ["Male", "Female"];
    public static readonly string[] Bloods = ["A+", "A-", "B+", "B-", "O+", "O-", "AB+", "AB-"];

    public async Task OnGetAsync()
    {
        Session = int.TryParse(Request.Query["session"], out var s) && s == School.CurrentYear + 1 ? s : School.CurrentYear;
        await Load();
    }

    async Task Load()
    {
        Categories = await Db.List<StudentCategory>("dbo.usp_StudentCategory_List");
        Existing = await Db.List<EditModel.PickRow>("dbo.usp_Student_Pick");
    }

    public async Task<IActionResult> OnPostAsync(string rows, int session, string? file)
    {
        SourceFile = file;
        Session = session == School.CurrentYear + 1 ? session : School.CurrentYear;
        List<Dictionary<string, string?>> list;
        try { list = JsonSerializer.Deserialize<List<Dictionary<string, string?>>>(rows ?? "") ?? []; }
        catch (JsonException) { Flash("The sheet could not be read", "error"); await Load(); return Page(); }
        Categories = await Db.List<StudentCategory>("dbo.usp_StudentCategory_List");

        var n = 0;
        foreach (var r in list)
        {
            n++;
            string? V(string k) => r.TryGetValue(k, out var v) && !string.IsNullOrWhiteSpace(v) ? v.Trim() : null;
            var rowNo = int.TryParse(V("_row"), out var rn) ? rn : n + 1;
            var name = V("name") ?? "";
            var err = new List<string>();
            var cls = Classes.FirstOrDefault(c => string.Equals(c.Name, V("cls"), StringComparison.OrdinalIgnoreCase) || string.Equals("Class " + V("cls"), c.Name, StringComparison.OrdinalIgnoreCase));
            var gender = V("gender")?.ToUpperInvariant() switch { "M" or "MALE" => "Male", "F" or "FEMALE" => "Female", _ => null };
            var sec = V("section") is { } sv ? SectionNames.FirstOrDefault(x => string.Equals(x, sv, StringComparison.OrdinalIgnoreCase)) ?? sv : null;
            var phone = new string((V("phone") ?? "").Where(char.IsDigit).ToArray());
            if (phone.StartsWith("8801")) phone = phone[2..];
            if (phone.Length == 10 && phone.StartsWith('1')) phone = "0" + phone;   // Excel drops the leading 0
            if (name.Length == 0) err.Add("Name missing");
            if (gender == null) err.Add("Gender must be Male/Female");
            if (cls == null) err.Add(V("cls") == null ? "Class missing" : $"Unknown class “{V("cls")}”");
            if (!IsSection(sec)) err.Add(sec == null ? "Section missing" : $"Unknown section “{sec}”");
            if (phone.Length != 11 || !phone.StartsWith("01")) err.Add("Invalid phone");
            int? roll = int.TryParse(V("roll"), out var ro) && ro > 0 ? ro : null;
            var shift = V("shift") is { } shn ? Shifts.FirstOrDefault(x => string.Equals(x.Name, shn, StringComparison.OrdinalIgnoreCase)) : Shifts.FirstOrDefault();
            if (shift == null) err.Add($"Unknown shift “{V("shift")}”");
            if (roll == null) err.Add("Roll must be a number");
            DateTime? D(string k, string label) { var s = V(k); if (s == null) return null; if (DateTime.TryParse(s, CultureInfo.InvariantCulture, DateTimeStyles.None, out var d)) return d; err.Add(label + " not YYYY-MM-DD"); return null; }
            var dob = D("dob", "DOB"); var adm = D("admission", "Admission date");
            var blood = V("blood")?.ToUpperInvariant().Replace(" ", "");
            if (blood != null && !Bloods.Contains(blood)) blood = null;            // warning only: ignored
            var id = V("id");
            if (id != null && (id.Length != 8 || !id.All(char.IsDigit))) err.Add("Student ID must be 8 digits");
            var sess = int.TryParse(V("session")?[..Math.Min(4, V("session")!.Length)], out var se) ? se : Session;
            if (sess != School.CurrentYear && sess != School.CurrentYear + 1) err.Add($"Session must be {School.CurrentYear} or {School.CurrentYear + 1}");
            else if (adm.HasValue && adm.Value.Year > sess) err.Add($"Admission date is after session {sess}");
            var email = V("email");
            if (email != null && !System.Text.RegularExpressions.Regex.IsMatch(email, @"^[^@\s]+@[^@\s]+\.[^@\s]+$")) err.Add("Invalid email");
            if (id != null && err.Count == 0 && await Db.One<SmsWeb.Data.Student>("dbo.usp_Student_Get", new { StudentId = id }) != null) err.Add("Student ID already exists");
            var cat = V("category") is { } cn ? Categories.FirstOrDefault(c => string.Equals(c.Name, cn, StringComparison.OrdinalIgnoreCase)) : Categories.FirstOrDefault();
            if (cat == null) err.Add($"Unknown category “{V("category")}”");
            if (err.Count > 0) { Results.Add(new(rowNo, "error", null, name, string.Join("; ", err))); continue; }

            var father = V("father"); var mother = V("mother");
            var pwd = V("password") ?? "1";
            try
            {
                var newId = await Db.One<string>("dbo.usp_Student_Save", new
                {
                    StudentId = id, Name = System.Text.RegularExpressions.Regex.Replace(name, @"\s+", " "), Gender = gender, DateOfBirth = dob, BloodGroup = blood,
                    ClassId = cls!.ClassId, Section = sec, Roll = roll, ShiftId = shift!.ShiftId,
                    Guardian = father ?? mother, Relation = father != null ? "Father" : mother != null ? "Mother" : null,
                    Phone = phone, Email = email, Address = V("address"), AdmissionDate = adm ?? DateTime.Today, SessionYear = sess, Password = pwd,
                    FatherName = father, MotherName = mother, CategoryId = cat!.CategoryId
                });
                Results.Add(new(rowNo, "ok", newId, name, $"{cls.Name}-{sec}{(MultiShift ? " · " + shift.Name : "")} · session {sess}"));
                Added.Add(await Describe(newId!, pwd, cat.Name));
            }
            catch (Exception ex) when (Data.Db.UserMessage(ex) is { } msg) { Results.Add(new(rowNo, "error", null, name, msg)); }
        }
        var ok = Added.Count;
        Flash(ok == Results.Count ? $"{ok} student(s) added" : $"{ok} added · {Results.Count - ok} row(s) skipped", ok == Results.Count ? "success" : "warning");
        Existing = await Db.List<EditModel.PickRow>("dbo.usp_Student_Pick");
        return Page();
    }

    /// <summary>The new student with the months and amounts charged for the session (template result table).</summary>
    async Task<Created> Describe(string id, string pwd, string category)
    {
        var s = (await Db.One<SmsWeb.Data.Student>("dbo.usp_Student_Get", new { StudentId = id }))!;
        var (sum, lines) = await Db.Multi("dbo.usp_Student_Ledger", new { StudentId = id }, async g => (await g.ReadFirstAsync<LedgerSummary>(), (await g.ReadAsync<LedgerLine>()).ToList()));
        var ms = lines.Where(l => l.FeeType == "Monthly" && l.FeeYear == s.SessionYear && l.FeeMonth.HasValue).Select(l => (int)l.FeeMonth!.Value).Distinct().OrderBy(m => m).ToList();
        var months = ms.Count == 0 ? "—" : $"{Fmt.Month(ms[0])}–{Fmt.Month(ms[^1])} {s.SessionYear}";
        return new(id, s.Name, s.ClassName, s.Section, s.SessionYear, s.Roll ?? 0, category, s.Phone, pwd, s.FatherName, months, ms.Count,
            lines.Where(l => l.FeeYear == s.SessionYear).Sum(l => l.Amount), sum.Due ?? 0, lines.Any(l => !l.IsDue));
    }
}
