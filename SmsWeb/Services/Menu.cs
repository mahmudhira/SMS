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
        /* everyday: always visible on top */
        new("Main", "Dashboard", "bi-grid-1x2", "/Admin", Roles.AllStaff, "dashboard"),
        new(null, "Fee Collection", "bi-cash-coin", "/Admin/Collection", Roles.Fees, "collection"),
        new(null, "Notice Board", "bi-megaphone", "/Admin/Notices", Roles.AllStaff, "notices"),
        new(null, "My Routine", "bi-calendar-week", "/Admin/Routine/Mine", Roles.Teacher, "routine-mine"),
        new(null, "My Profile", "bi-person-vcard", "/Admin/Me", Roles.Teacher, "me"),
        new(null, "My Leave", "bi-calendar2-heart", "/Admin/Leave/Mine", Roles.AllStaff, "leave-mine"),

        /* academic */
        new("Students", "Student List", "bi-people", "/Admin/Students", Roles.Fees, "students"),
        new(null, "Add Student", "bi-person-plus", "/Admin/Students/Edit", Roles.Office, "student-add"),
        new(null, "Bulk Add Students", "bi-file-earmark-spreadsheet", "/Admin/Students/Bulk", Roles.Office, "student-bulk"),
        new(null, "Promotion", "bi-arrow-up-circle", "/Admin/Students/Promotion", Roles.Office, "promotion"),
        new("Attendance", "Student Attendance", "bi-person-check", "/Admin/Attendance/Students", Roles.Marks, "att-students"),
        new(null, "Staff Attendance", "bi-clipboard-check", "/Admin/Attendance/Staff", Roles.Office, "att-staff"),
        new(null, "Leave Management", "bi-calendar2-x", "/Admin/Leave", Roles.Office, "leave"),
        new(null, "Holiday Calendar", "bi-calendar-event", "/Admin/Holidays", Roles.AllStaff, "holidays"),
        new("Class & Exam", "Class Routine", "bi-table", "/Admin/Routine", Roles.Office, "routine"),
        new(null, "Exam Setup", "bi-journal-bookmark", "/Admin/Exams/Setup", Roles.Office, "exam-setup"),
        new(null, "Marks Entry", "bi-pencil-square", "/Admin/Exams/Marks", Roles.Marks, "marks"),
        new(null, "Results & Cards", "bi-award", "/Admin/Exams/Results", Roles.Office, "results"),

        /* accounts */
        new("Fee Setup", "Fee Components", "bi-ui-checks-grid", "/Admin/Fees/Heads", Roles.Office, "feeheads"),
        new(null, "Fee Configuration", "bi-sliders", "/Admin/Fees/ClassFees", Roles.Office, "classfees"),
        new(null, "Payable Months", "bi-calendar3", "/Admin/Fees/PayableMonths", Roles.Office, "payable-months"),
        new(null, "Adhoc Fee Upload", "bi-file-earmark-arrow-up", "/Admin/Fees/AdhocUpload", Roles.Office, "adhoc-upload"),
        new("Payroll & Expense", "Salary Payment", "bi-wallet", "/Admin/Salary", Roles.Fees, "salary"),
        new(null, "Special Payment", "bi-gift", "/Admin/Salary/Special", Roles.Fees, "special-pay"),
        new(null, "Expenditure", "bi-journal-minus", "/Admin/Expenses", Roles.Fees, "expenses"),
        new("Reports", "Collection Report", "bi-receipt", "/Admin/Reports/Collection", Roles.Fees, "report-collection"),
        new(null, "Due List", "bi-exclamation-circle", "/Admin/Reports/Due", Roles.Fees, "report-due"),
        new(null, "Waiver Report", "bi-dash-circle", "/Admin/Reports/Waiver", Roles.Fees, "report-waiver"),
        new(null, "Income vs Expense", "bi-bar-chart-line", "/Admin/Reports/IncomeExpense", Roles.Fees, "report-income-expense"),
        new(null, "Salary Report", "bi-wallet2", "/Admin/Reports/Salary", Roles.Fees, "report-salary"),
        new(null, "Void / Reversal Log", "bi-arrow-counterclockwise", "/Admin/Reports/Void", Roles.Fees, "report-void"),
        new(null, "Attendance Report", "bi-calendar-check", "/Admin/Reports/Attendance", Roles.Office, "report-attendance"),
        new(null, "Promotion Report", "bi-graph-up-arrow", "/Admin/Reports/Promotion", Roles.Office, "report-promotion"),

        /* administration */
        new("System", "Staff", "bi-person-badge", "/Admin/Staff", Roles.Office, "staff"),
        new(null, "Users & Access", "bi-shield-lock", "/Admin/Users", Roles.Admin, "users"),
        new(null, "Settings", "bi-gear", "/Admin/Settings", Roles.Admin, "settings"),
    ];

    /// <summary>The section an item belongs to: the nearest section header at or above it.</summary>
    public static string SectionOf(MenuItem m) => Items.Take(Array.IndexOf(Items, m) + 1).LastOrDefault(x => x.Section != null)?.Section ?? "Main";

    public static string SectionIcon(string section) => section switch
    {
        "Students" => "bi-people", "Attendance" => "bi-person-check", "Class & Exam" => "bi-mortarboard", "Fee Setup" => "bi-sliders",
        "Payroll & Expense" => "bi-wallet2", "Reports" => "bi-bar-chart-line", "System" => "bi-gear", _ => "bi-folder"
    };

    /// <summary>Colour of a group's icon tile in the sidebar.</summary>
    public static string SectionTone(string section) => section switch
    {
        "Students" => "blue", "Attendance" => "green", "Class & Exam" => "violet", "Fee Setup" => "amber",
        "Payroll & Expense" => "teal", "Reports" => "pink", _ => "slate"
    };

    /// <summary>Heading a group is listed under in the sidebar (null = top, no heading).</summary>
    public static string? ZoneOf(string section) => section switch
    {
        "Main" => null,
        "Students" or "Attendance" or "Class & Exam" => "Academic",
        "Fee Setup" or "Payroll & Expense" or "Reports" => "Accounts",
        _ => "Administration"
    };

    /// <summary>Key under which the signed-in user's own menu list (or null = all of the role) is kept for the request.</summary>
    public const string AccessKey = "menuAccess";

    /// <summary>Pages reached from inside other pages, open to anyone whose role allows them.</summary>
    static readonly string[] Open = ["/Admin/Salary/Payslip", "/Admin/Salary/Special/Slip", "/Admin/Routine/Print"];
    /// <summary>Pages with no menu of their own that belong to another menu.</summary>
    static readonly (string Path, string Key)[] Aliases = [("/Admin/Exams/Card", "results")];

    public static bool InRole(MenuItem m, string? role) => role != null && m.Roles.Split(',').Contains(role);
    /// <summary>The menus a role can be given (and gets by default).</summary>
    public static IEnumerable<MenuItem> OfRole(string? role) => Items.Where(i => InRole(i, role));

    /// <summary>A stored menu list; null or empty means every menu of the role.</summary>
    public static HashSet<string>? Parse(string? s) =>
        string.IsNullOrWhiteSpace(s) ? null : s.Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries).ToHashSet(StringComparer.OrdinalIgnoreCase);

    /// <summary>The menu a URL belongs to: the longest menu URL it starts with (the dashboard only on an exact match).</summary>
    public static MenuItem? Match(string path)
    {
        foreach (var (p, k) in Aliases)
            if (path.Equals(p, StringComparison.OrdinalIgnoreCase) || path.StartsWith(p + "/", StringComparison.OrdinalIgnoreCase)) return Items.First(i => i.Key == k);
        return Items.Where(i => path.Equals(i.Url, StringComparison.OrdinalIgnoreCase) || (i.Url != "/Admin" && path.StartsWith(i.Url + "/", StringComparison.OrdinalIgnoreCase)))
                    .OrderByDescending(i => i.Url.Length).FirstOrDefault();
    }

    /// <summary>True when the user's menu list lets them open this URL. Pages with no menu are left to the role check.</summary>
    public static bool Allows(ISet<string>? keys, string path, string? handler)
    {
        if (keys == null) return true;
        if (Open.Any(p => path.Equals(p, StringComparison.OrdinalIgnoreCase))) return true;
        if (path.Equals("/Admin/Me", StringComparison.OrdinalIgnoreCase) && string.Equals(handler, "CheckIn", StringComparison.OrdinalIgnoreCase)) return true;
        var m = Match(path);
        return m == null || keys.Contains(m.Key);
    }

    public static IEnumerable<MenuItem> For(ClaimsPrincipal user, ISet<string>? keys = null) =>
        Items.Where(i => i.Roles.Split(',').Any(user.IsInRole) && (keys == null || keys.Contains(i.Key))
                         && (i.Key != "leave-mine" || !string.IsNullOrEmpty(user.FindFirstValue("staffId"))));   // own leave needs a staff record

    public static IEnumerable<MenuItem> For(HttpContext ctx) => For(ctx.User, ctx.Items[AccessKey] as ISet<string>);

    /// <summary>True when the signed-in user may open the menu with this key.</summary>
    public static bool Can(HttpContext ctx, string key) => For(ctx).Any(m => m.Key == key);
}
