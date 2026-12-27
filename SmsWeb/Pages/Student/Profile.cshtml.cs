using SmsWeb.Data;

namespace SmsWeb.Pages.Student;

public class ProfileModel(Db db) : StudentPage(db)
{
    public List<StudentYear> Years { get; set; } = [];
    public StudentMonths Months { get; set; } = new();
    public async Task OnGetAsync()
    {
        await LoadMe();
        Years = await Db.List<StudentYear>("dbo.usp_Student_Years", new { Me.StudentId });
        Months = await Db.One<StudentMonths>("dbo.usp_Student_PayableMonths", new { Me.StudentId }) ?? new();
    }
}
