using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using SmsWeb.Data;

namespace SmsWeb.Pages.Admin.Exams;

[Authorize(Roles = Roles.Office)]
public class SubjectsModel(Db db) : AppPage(db)
{
    [BindProperty(SupportsGet = true)] public int ClassId { get; set; }
    public List<SubjectRow> All { get; set; } = [];
    public List<SubjectRow> Rows => All.Where(s => s.ClassId == ClassId).ToList();
    public List<StaffRow> Teachers { get; set; } = [];

    public async Task OnGetAsync()
    {
        if (ClassId == 0) ClassId = Classes.First(c => c.Name == "KG")?.ClassId ?? Classes.First().ClassId;
        All = await Db.List<SubjectRow>("dbo.usp_Subject_List");
        Teachers = (await Db.List<StaffRow>("dbo.usp_Staff_List", new { Designation = "Teacher" })).Where(t => t.Status == "Active").ToList();
    }

    IActionResult Home() => Redirect($"/Admin/Exams/Subjects?classId={ClassId}");

    public async Task<IActionResult> OnPostAddAsync(string name, string? teacherStaffId)
    {
        if (!string.IsNullOrWhiteSpace(name))
            await Try(() => Db.Exec("dbo.usp_Subject_Save", new { SubjectId = (int?)null, ClassId, Name = name.Trim(), TeacherStaffId = string.IsNullOrEmpty(teacherStaffId) ? null : teacherStaffId }), $"{name.Trim()} added");
        return Home();
    }
    public async Task<IActionResult> OnPostRenameAsync(int subjectId, string name, string? teacherStaffId)
    {
        if (!string.IsNullOrWhiteSpace(name))
            await Try(() => Db.Exec("dbo.usp_Subject_Save", new { SubjectId = subjectId, ClassId, Name = name.Trim(), TeacherStaffId = string.IsNullOrEmpty(teacherStaffId) ? null : teacherStaffId }), "Subject saved");
        return Home();
    }
    public async Task<IActionResult> OnPostTeacherAsync(int subjectId, string? teacherStaffId)
    {
        await Try(() => Db.Exec("dbo.usp_Subject_SetTeacher", new { SubjectId = subjectId, TeacherStaffId = teacherStaffId }), string.IsNullOrEmpty(teacherStaffId) ? "Teacher removed" : "Subject teacher tagged");
        return Home();
    }
    public async Task<IActionResult> OnPostMoveAsync(int subjectId, int dir)
    {
        await Db.Exec("dbo.usp_Subject_Move", new { SubjectId = subjectId, Direction = dir });
        return Home();
    }
    public async Task<IActionResult> OnPostRemoveAsync(int subjectId)
    {
        await Try(() => Db.Exec("dbo.usp_Subject_Remove", new { SubjectId = subjectId }), "Subject removed");
        return Home();
    }
    public async Task<IActionResult> OnPostCopyAsync(int[] to, bool withTeachers)
    {
        foreach (var c in to.Where(c => c != ClassId))
            await Db.Exec("dbo.usp_Subject_CopyToClass", new { FromClassId = ClassId, ToClassId = c, WithTeachers = withTeachers });
        Flash(to.Length > 0 ? $"Copied to {to.Length} class{(to.Length > 1 ? "es" : "")}" : "Choose at least one class", to.Length > 0 ? "success" : "error");
        return Home();
    }
}
