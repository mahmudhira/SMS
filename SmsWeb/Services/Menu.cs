using System.Security.Claims;

namespace SmsWeb;

public static class Roles
{
    public const string Admin = "Admin", Manager = "Manager", Accountant = "Accountant", Teacher = "Teacher";
    public const string Fees = "Admin,Manager,Accountant";
    public const string Office = "Admin,Manager";
    public const string Marks = "Admin,Manager,Teacher";
    public const string AllStaff = "Admin,Manager,Accountant,Teacher";
}

public record MenuItem(string? Section, string Title, string Icon, string Url, string Roles, string Key);

/// <summary>Sidebar menu. Each item lists the roles that may open it.</summary>
public static class Menu
{
    public static readonly MenuItem[] Items =
    [
        new("Main", "Dashboard", "bi-grid-1x2", "/Admin", Roles.AllStaff, "dashboard"),
        new(null, "Fee Collection", "bi-cash-coin", "/Admin/Collection", Roles.Fees, "collection"),
        new(null, "My Profile", "bi-person-vcard", "/Admin/Me", Roles.Teacher, "me"),
        new("Students", "Student List", "bi-people", "/Admin/Students", Roles.Fees, "students"),
        new(null, "Add Student", "bi-person-plus", "/Admin/Students/Edit", Roles.Office, "student-add"),
        new(null, "Bulk Add Students", "bi-file-earmark-spreadsheet", "/Admin/Students/Bulk", Roles.Office, "student-bulk"),
        new(null, "Promotion", "bi-arrow-up-circle", "/Admin/Students/Promotion", Roles.Office, "promotion"),
        new("Attendance", "Student Attendance", "bi-person-check", "/Admin/Attendance/Students", Roles.Marks, "att-students"),
        new(null, "Staff Attendance", "bi-clipboard-check", "/Admin/Attendance/Staff", Roles.Office, "att-staff"),
        new(null, "Holiday Calendar", "bi-calendar-event", "/Admin/Holidays", Roles.AllStaff, "holidays"),
        new("Exam & Result", "Exam Setup", "bi-journal-bookmark", "/Admin/Exams/Setup", Roles.Office, "exam-setup"),
        new(null, "Marks Entry", "bi-pencil-square", "/Admin/Exams/Marks", Roles.Marks, "marks"),
        new(null, "Results & Cards", "bi-award", "/Admin/Exams/Results", Roles.Office, "results"),
        new("Staff & Accounts", "Staff", "bi-person-badge", "/Admin/Staff", Roles.Office, "staff"),
        new(null, "Salary Payment", "bi-wallet", "/Admin/Salary", Roles.Fees, "salary"),
        new(null, "Special Payment", "bi-gift", "/Admin/Salary/Special", Roles.Fees, "special-pay"),
        new(null, "Expenditure", "bi-journal-minus", "/Admin/Expenses", Roles.Fees, "expenses"),
        new("Fees Setup", "Fee Components", "bi-ui-checks-grid", "/Admin/Fees/Heads", Roles.Office, "feeheads"),
        new(null, "Fee Configuration", "bi-sliders", "/Admin/Fees/ClassFees", Roles.Office, "classfees"),
        new(null, "Payable Months", "bi-calendar3", "/Admin/Fees/PayableMonths", Roles.Office, "payable-months"),
        new(null, "Adhoc Fee Upload", "bi-file-earmark-arrow-up", "/Admin/Fees/AdhocUpload", Roles.Office, "adhoc-upload"),
        new("Reports", "Collection Report", "bi-receipt", "/Admin/Reports/Collection", Roles.Fees, "report-collection"),
        new(null, "Due List", "bi-exclamation-circle", "/Admin/Reports/Due", Roles.Fees, "report-due"),
        new(null, "Waiver Report", "bi-dash-circle", "/Admin/Reports/Waiver", Roles.Fees, "report-waiver"),
        new(null, "Salary Report", "bi-wallet2", "/Admin/Reports/Salary", Roles.Fees, "report-salary"),
        new(null, "Income vs Expense", "bi-bar-chart-line", "/Admin/Reports/IncomeExpense", Roles.Fees, "report-income-expense"),
        new(null, "Attendance Report", "bi-calendar-check", "/Admin/Reports/Attendance", Roles.Office, "report-attendance"),
        new(null, "Promotion Report", "bi-graph-up-arrow", "/Admin/Reports/Promotion", Roles.Office, "report-promotion"),
        new(null, "Void / Reversal Log", "bi-arrow-counterclockwise", "/Admin/Reports/Void", Roles.Fees, "report-void"),
        new("System", "Users & Access", "bi-shield-lock", "/Admin/Users", Roles.Admin, "users"),
        new(null, "Settings", "bi-gear", "/Admin/Settings", Roles.Admin, "settings"),
    ];

    /// <summary>The section an item belongs to: the nearest section header at or above it.</summary>
    public static string SectionOf(MenuItem m) => Items.Take(Array.IndexOf(Items, m) + 1).LastOrDefault(x => x.Section != null)?.Section ?? "Main";

    public static string SectionIcon(string section) => section switch
    {
        "Students" => "bi-people", "Attendance" => "bi-person-check", "Exam & Result" => "bi-mortarboard", "Staff & Accounts" => "bi-briefcase",
        "Fees Setup" => "bi-sliders", "Reports" => "bi-bar-chart-line", "System" => "bi-gear", _ => "bi-folder"
    };

    public static IEnumerable<MenuItem> For(ClaimsPrincipal user) =>
        Items.Where(i => i.Roles.Split(',').Any(user.IsInRole));
}
