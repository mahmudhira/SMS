namespace SmsWeb.Data;

/* ---------- salary & expenditure ---------- */
public class SalaryRevision
{
    public int StaffSalaryId { get; set; }
    public string StaffId { get; set; } = "";
    public decimal Amount { get; set; }
    public DateTime EffectiveDate { get; set; }
    public string? Note { get; set; }
    public string? CreatedBy { get; set; }
}

public class SalaryMonthRow
{
    public string StaffId { get; set; } = "";
    public string Name { get; set; } = "";
    public string Designation { get; set; } = "";
    public string? Subject { get; set; }
    public string Status { get; set; } = "";
    public decimal? Basic { get; set; }
    public DateTime? EffectiveDate { get; set; }
    public int? SalaryPaymentId { get; set; }
    public decimal? PaidBasic { get; set; }
    public decimal? Bonus { get; set; }
    public decimal? Deduction { get; set; }
    public decimal? Net { get; set; }
    public string? Note { get; set; }
    public DateTime? PayDate { get; set; }
    public string? Channel { get; set; }
    public string? Voucher { get; set; }
    public string? ExpenseId { get; set; }
    public string? PaidBy { get; set; }
    public bool IsPaid => SalaryPaymentId != null;
}

public class SalaryPayment
{
    public int SalaryPaymentId { get; set; }
    public string StaffId { get; set; } = "";
    public string Name { get; set; } = "";
    public string Designation { get; set; } = "";
    public string? Subject { get; set; }
    public string? Phone { get; set; }
    public int PayYear { get; set; }
    public int PayMonth { get; set; }
    public decimal Basic { get; set; }
    public decimal Bonus { get; set; }
    public decimal Deduction { get; set; }
    public decimal Net { get; set; }
    public string? Note { get; set; }
    public DateTime PayDate { get; set; }
    public string Channel { get; set; } = "";
    public string? Voucher { get; set; }
    public string? ExpenseId { get; set; }
    public string? PaidBy { get; set; }
    public bool IsVoid { get; set; }
    public string? VoidReason { get; set; }
    public string? VoidBy { get; set; }
    public DateTime? VoidAt { get; set; }
    public string Period => $"{Fmt.Month(PayMonth)} {PayYear}";
}

public class SalaryPayResult
{
    public int Paid { get; set; }
    public decimal Total { get; set; }
    public string? FirstExpense { get; set; }
    public string? LastExpense { get; set; }
}

public class ExpenseCategory
{
    public int CategoryId { get; set; }
    public string Name { get; set; } = "";
    public bool IsSystem { get; set; }
}

public class ExpenseRow
{
    public string ExpenseId { get; set; } = "";
    public DateTime ExpenseDate { get; set; }
    public int CategoryId { get; set; }
    public string Category { get; set; } = "";
    public decimal Amount { get; set; }
    public string Remarks { get; set; } = "";
    public string Channel { get; set; } = "";
    public string? Voucher { get; set; }
    public bool IsAuto { get; set; }
    public string? CreatedBy { get; set; }
    public DateTime CreatedAt { get; set; }
    public DateTime? EditedAt { get; set; }
    public bool IsVoid { get; set; }
    public string? VoidReason { get; set; }
    public string? VoidBy { get; set; }
    public DateTime? VoidAt { get; set; }
    public int? SalaryPaymentId { get; set; }
    public int? PayYear { get; set; }
    public int? PayMonth { get; set; }
}

public class ExpenseSummary
{
    public decimal Today { get; set; }
    public int TodayCount { get; set; }
    public decimal Month { get; set; }
    public decimal SalaryYear { get; set; }
    public decimal Year { get; set; }
    public int YearCount { get; set; }
}

/* ---------- holidays & attendance ---------- */
public class Holiday
{
    public DateTime HolidayDate { get; set; }
    public string Title { get; set; } = "";
    public string HolidayType { get; set; } = "";
    public string? CreatedBy { get; set; }
}

public class AttSheetHeader
{
    public string OffReason { get; set; } = "";
    public string? TakenBy { get; set; }
    public DateTime? TakenAt { get; set; }
    public int Marked { get; set; }
    public string? ClassTeacher { get; set; }
}

public class StudentAttRow
{
    public string StudentId { get; set; } = "";
    public string Name { get; set; } = "";
    public int Roll { get; set; }
    public string? Gender { get; set; }
    public string? Status { get; set; }
    public int Absent30 { get; set; }
}

public class StaffAttRow
{
    public string StaffId { get; set; } = "";
    public string Name { get; set; } = "";
    public string Designation { get; set; } = "";
    public string? Status { get; set; }
    public TimeSpan? InTime { get; set; }
    public bool IsSelf { get; set; }
}

public class AttDay
{
    public DateTime AttDate { get; set; }
    public string Status { get; set; } = "";
    public TimeSpan? InTime { get; set; }
    public bool IsSelf { get; set; }
}

public class AttToday
{
    public string TodayOff { get; set; } = "";
    public string? TodayStatus { get; set; }
    public TimeSpan? TodayIn { get; set; }
}

public class AttOverviewRow
{
    public int ClassId { get; set; }
    public string ClassName { get; set; } = "";
    public string Section { get; set; } = "";
    public int ShiftId { get; set; } = 1;
    public string? ShiftName { get; set; }
    public int Students { get; set; }
    public int Marked { get; set; }
    public int Present { get; set; }
    public int Absent { get; set; }
    public string? ClassTeacher { get; set; }
    public string? OffReason { get; set; }
}

public class AttSummaryRow
{
    public string StudentId { get; set; } = "";
    public string StaffId { get; set; } = "";
    public string Name { get; set; } = "";
    public string? ClassName { get; set; }
    public string? Section { get; set; }
    public int Roll { get; set; }
    public string? Designation { get; set; }
    public int SchoolDays { get; set; }
    public int Taken { get; set; }
    public int P { get; set; }
    public int A { get; set; }
    public int L { get; set; }
    public int V { get; set; }
    public int SelfCheckIns { get; set; }
    /// <summary>Present + late as a share of the days attendance was taken.</summary>
    public decimal Pct => Taken == 0 ? 0 : Math.Round((P + L) * 100m / Taken, 1);
}

/* ---------- payable months & promotion ---------- */
public class ClassMonth
{
    public int ClassId { get; set; }
    public int FeeMonth { get; set; }
}

public class CustomMonthStudent
{
    public string StudentId { get; set; } = "";
    public string Name { get; set; } = "";
    public int ClassId { get; set; }
    public string Section { get; set; } = "";
    public int Roll { get; set; }
    public string? Months { get; set; }
}

public class StudentMonths
{
    public bool CustomMonths { get; set; }
    public string? Months { get; set; }
    public List<int> List => (Months ?? "").Split(',', StringSplitOptions.RemoveEmptyEntries).Select(int.Parse).ToList();
}

public class PromotionRow
{
    public string StudentId { get; set; } = "";
    public string Name { get; set; } = "";
    public string? Gender { get; set; }
    public string Section { get; set; } = "";
    public int Roll { get; set; }
    public string Status { get; set; } = "";
    public string? InactiveReason { get; set; }
    public int SessionYear { get; set; }
    public string? Outcome { get; set; }
    public int? ToClassId { get; set; }
    public string? ToClassName { get; set; }
    public DateTime? PromotedAt { get; set; }
    public string? OverrideReason { get; set; }
    public decimal Due { get; set; }
}

public class PromotionReportRow
{
    public string StudentId { get; set; } = "";
    public string Name { get; set; } = "";
    public string FromClass { get; set; } = "";
    public string Section { get; set; } = "";
    public int Roll { get; set; }
    public string Outcome { get; set; } = "";
    public string? ToClass { get; set; }
    public decimal DueAtPromotion { get; set; }
    public string? OverrideReason { get; set; }
    public string? CreatedBy { get; set; }
    public DateTime CreatedAt { get; set; }
}

public class StudentYear
{
    public int SessionYear { get; set; }
    public int ClassId { get; set; }
    public string ClassName { get; set; } = "";
    public string Section { get; set; } = "";
    public int Roll { get; set; }
    public bool IsCurrent { get; set; }
    public string? Outcome { get; set; }
    public string? OverrideReason { get; set; }
    public DateTime? PromotedAt { get; set; }
    public decimal DueAtPromotion { get; set; }
}

/* ---------- reports & dashboard ---------- */
public class IncomeExpenseMonth
{
    public int Month { get; set; }
    public decimal Income { get; set; }
    public decimal Salary { get; set; }
    public decimal OtherExpense { get; set; }
    public decimal Expense => Salary + OtherExpense;
    public decimal Net => Income - Expense;
}

public class CategoryAmount
{
    public string Category { get; set; } = "";
    public decimal Amount { get; set; }
    public int Entries { get; set; }
}

public class SalaryReportRow
{
    public string StaffId { get; set; } = "";
    public string Name { get; set; } = "";
    public string Designation { get; set; } = "";
    public string Status { get; set; } = "";
    public decimal Salary { get; set; }
    public int? PayMonth { get; set; }
    public decimal? Net { get; set; }
    public int? SalaryPaymentId { get; set; }
}

public class WaiverRow
{
    public string ReceiptNo { get; set; } = "";
    public DateTime ReceiptDate { get; set; }
    public string StudentId { get; set; } = "";
    public string StudentName { get; set; } = "";
    public string ClassName { get; set; } = "";
    public string Section { get; set; } = "";
    public decimal SubTotal { get; set; }
    public decimal Waiver { get; set; }
    public string? WaiverReason { get; set; }
    public decimal Total { get; set; }
    public string? CreatedBy { get; set; }
}

public class VoidRow
{
    public string Kind { get; set; } = "";
    public string Ref { get; set; } = "";
    public string Party { get; set; } = "";
    public decimal Amount { get; set; }
    public DateTime EntryDate { get; set; }
    public string? Reason { get; set; }
    public string? VoidBy { get; set; }
    public DateTime? VoidAt { get; set; }
    public string? Link { get; set; }
    public string? Detail { get; set; }
}

public class DashboardAccounts
{
    public decimal MonthExpense { get; set; }
    public decimal YearExpense { get; set; }
    public int SalaryYear { get; set; }
    public int SalaryMonth { get; set; }
    public int SalaryUnpaid { get; set; }
    public string TodayOff { get; set; } = "";
    public int StudentsPresent { get; set; }
    public int StudentsMarked { get; set; }
    public int StaffPresent { get; set; }
    public string? NextHoliday { get; set; }
    public DateTime? NextHolidayDate { get; set; }
}

public class AdhocBatch
{
    public int BatchId { get; set; }
    public string BatchNo { get; set; } = "";
    public DateTime CreatedAt { get; set; }
    public string FeeHead { get; set; } = "";
    public string ClassLabel { get; set; } = "";
    public int FeeYear { get; set; }
    public int FeeMonth { get; set; }
    public string? Remarks { get; set; }
    public string FileName { get; set; } = "";
    public int RowCnt { get; set; }
    public decimal Total { get; set; }
    public string CreatedBy { get; set; } = "";
}

public class AdhocCharge
{
    public int StudentFeeId { get; set; }
    public int FeeYear { get; set; }
    public int FeeMonth { get; set; }
    public string FeeHead { get; set; } = "";
    public string? Code { get; set; }
    public string? Particulars { get; set; }
    public decimal Amount { get; set; }
    public decimal Paid { get; set; }
    public string? BatchNo { get; set; }
}

public class AdhocPosted { public string BatchNo { get; set; } = ""; public int RowCnt { get; set; } public decimal Total { get; set; } }

/* ---------- special payments ---------- */
public class SpecialHead
{
    public int HeadId { get; set; }
    public string Name { get; set; } = "";
    public string? Description { get; set; }
    public bool IsActive { get; set; }
    public int SortOrder { get; set; }
    public int Payments { get; set; }
    public decimal Total { get; set; }
}

public class SpecialPayment
{
    public int SpecialPaymentId { get; set; }
    public string VoucherNo { get; set; } = "";
    public string StaffId { get; set; } = "";
    public string Name { get; set; } = "";
    public string Designation { get; set; } = "";
    public string? Subject { get; set; }
    public string? Phone { get; set; }
    public int HeadId { get; set; }
    public string Head { get; set; } = "";
    public decimal Amount { get; set; }
    public int? ForYear { get; set; }
    public int? ForMonth { get; set; }
    public string? Remarks { get; set; }
    public DateTime PayDate { get; set; }
    public string Channel { get; set; } = "";
    public string? Reference { get; set; }
    public string? ExpenseId { get; set; }
    public string PaidBy { get; set; } = "";
    public DateTime CreatedAt { get; set; }
    public bool IsVoid { get; set; }
    public string? VoidReason { get; set; }
    public string? VoidBy { get; set; }
    public DateTime? VoidAt { get; set; }
    public string Period => ForMonth is { } m && ForYear is { } y ? $"{Fmt.Month(m)} {y}" : "";
}

public class SpecialPayResult { public int Paid { get; set; } public decimal Total { get; set; } public string? FirstVoucher { get; set; } public string? LastVoucher { get; set; } public int? FirstId { get; set; } }

/* ---------- class teachers ---------- */
public class ClassTeacherRow
{
    public int ClassId { get; set; }
    public string ClassName { get; set; } = "";
    public string Section { get; set; } = "";
    public string? StaffId { get; set; }
    public string? TeacherName { get; set; }
    public int Students { get; set; }
    public int ShiftId { get; set; } = 1;
    public string? ShiftName { get; set; }
    public string Label => Week.Group(ClassName, Section, ShiftName);
}

public class TeacherClass
{
    public int ClassId { get; set; }
    public string ClassName { get; set; } = "";
    public string Section { get; set; } = "";
    public int ShiftId { get; set; } = 1;
    public string? ShiftName { get; set; }
    public string Label => Week.Group(ClassName, Section, ShiftName);
}

/* ---------- class routine ---------- */
public class RoutinePeriod
{
    public int PeriodId { get; set; }
    public int ShiftId { get; set; } = 1;
    public string Label { get; set; } = "";
    public TimeSpan StartTime { get; set; }
    public TimeSpan EndTime { get; set; }
    public bool IsBreak { get; set; }
    public int Used { get; set; }
    public string Time => $"{DateTime.Today.Add(StartTime):h:mm} – {DateTime.Today.Add(EndTime):h:mm tt}";
    public bool IsNow(DateTime now) => now.TimeOfDay >= StartTime && now.TimeOfDay < EndTime;
}

public class RoutineSlot
{
    public int DayNo { get; set; }
    public int PeriodId { get; set; }
    public int? SubjectId { get; set; }
    public string? Subject { get; set; }
    public string? TeacherStaffId { get; set; }
    public string? TeacherName { get; set; }
    public string? Room { get; set; }
    /* teacher view */
    public int ClassId { get; set; }
    public string? ClassName { get; set; }
    public string? Section { get; set; }
    public int ShiftId { get; set; }
    public string? ShiftName { get; set; }
    public TimeSpan StartTime { get; set; }
    public TimeSpan EndTime { get; set; }
    public string Group => Week.Group(ClassName ?? "", Section ?? "", ShiftName);
}

public class RoutineOverview
{
    public int ClassId { get; set; }
    public string ClassName { get; set; } = "";
    public string Section { get; set; } = "";
    public int Filled { get; set; }
    public int NoTeacher { get; set; }
}

/// <summary>School week and shifts. Set from the school settings at the start of every request (one school per app).</summary>
public static class Week
{
    /// <summary>Day numbers follow DayOfWeek (0 = Sunday); the week is shown from Saturday.</summary>
    public static readonly int[] All = [6, 0, 1, 2, 3, 4, 5];
    /// <summary>School days in week order (Saturday first). The other days are weekends.</summary>
    public static int[] SchoolDays { get; private set; } = [0, 1, 2, 3, 4];
    public static bool MultiShift { get; set; }

    public static void SetDays(string? csv)
    {
        var set = (csv ?? "").Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries)
            .Select(x => int.TryParse(x, out var d) ? d : -1).Where(d => d is >= 0 and <= 6).ToHashSet();
        SchoolDays = set.Count == 0 ? [0, 1, 2, 3, 4] : All.Where(set.Contains).ToArray();
    }

    public static bool IsSchoolDay(DateTime d) => SchoolDays.Contains((int)d.DayOfWeek);
    public static string Name(int d) => ((DayOfWeek)d).ToString();
    public static string Short(int d) => Name(d)[..3];
    public static IEnumerable<int> Weekends => All.Where(d => !SchoolDays.Contains(d));
    /// <summary>"Friday and Saturday" style list of the weekend days, or "none".</summary>
    public static string WeekendText
    {
        get
        {
            var w = Weekends.Select(d => Name(d) + "s").ToList();
            return w.Count == 0 ? "No weekly holiday" : w.Count == 1 ? w[0] : string.Join(", ", w.Take(w.Count - 1)) + " and " + w[^1];
        }
    }
    /// <summary>"Sat – Thu" or a list when the days are not in a row.</summary>
    public static string Range
    {
        get
        {
            var idx = SchoolDays.Select(d => Array.IndexOf(All, d)).ToArray();
            var inRow = idx.Zip(idx.Skip(1), (a, b) => b - a).All(x => x == 1);
            return SchoolDays.Length == 0 ? "" : inRow && SchoolDays.Length > 2 ? $"{Short(SchoolDays[0])} – {Short(SchoolDays[^1])}" : string.Join(", ", SchoolDays.Select(Short));
        }
    }
    /// <summary>Class-section label, with the shift when the school runs more than one.</summary>
    public static string Group(string cls, string sec, string? shift)
    {
        var g = sec.Length > 1 ? $"{cls} · {sec}" : $"{cls}-{sec}";      // long names (Dolon Chapa) read better with a dot
        return MultiShift && !string.IsNullOrEmpty(shift) ? $"{g} ({shift})" : g;
    }
}

/* ---------- notice board ---------- */
public class Notice
{
    public int NoticeId { get; set; }
    public string Title { get; set; } = "";
    public string? Body { get; set; }
    public string Category { get; set; } = "General";
    public string Audience { get; set; } = "All";
    public DateTime PublishDate { get; set; } = DateTime.Today;
    public DateTime? ExpiryDate { get; set; }
    public bool IsPinned { get; set; }
    public string? AttachmentPath { get; set; }
    public string? AttachmentName { get; set; }
    public string CreatedBy { get; set; } = "";
    public DateTime CreatedAt { get; set; }
    public DateTime? UpdatedAt { get; set; }
    public string? ClassCsv { get; set; }
    public string? ClassNames { get; set; }
    public int ExamRows { get; set; }
    public bool IsLive { get; set; }
    public int[] ClassIds => string.IsNullOrEmpty(ClassCsv) ? [] : ClassCsv.Split(',').Select(int.Parse).ToArray();
    public bool IsNew => (DateTime.Today - PublishDate).TotalDays <= 3;
    public string? Excerpt(int n = 140) => Body is null ? null : (Body.Length > n ? Body[..n].TrimEnd() + "…" : Body);

    /// <summary>Categories are set by the admin in Settings (dbo.LookupItem); these built-in ones keep their own colour and icon.</summary>
    static readonly string[] Palette = ["blue", "teal", "violet", "green", "amber"];
    public static string Tone(string c) => c switch
    {
        "Exam Routine" or "Exam" => "violet", "Holiday" => "amber", "Event" => "teal", "Fees" => "red", "Admission" => "green", "General" => "blue",
        _ => Palette[(int)((uint)c.Aggregate(17, (h, ch) => h * 31 + ch) % Palette.Length)]
    };
    public static string BadgeTone(string c) => Tone(c) switch { "amber" => "warning", "red" => "danger", "green" => "success", "blue" => "primary", var t => t };
    public static string Icon(string c) => c switch
    {
        "Exam Routine" => "bi-calendar2-week", "Exam" => "bi-journal-text", "Holiday" => "bi-calendar-event", "Event" => "bi-stars",
        "Fees" => "bi-cash-coin", "Admission" => "bi-person-plus", _ => "bi-megaphone"
    };
}

public class NoticeExamRow
{
    public int RowNo { get; set; }
    public DateTime ExamDate { get; set; }
    public TimeSpan? StartTime { get; set; }
    public TimeSpan? EndTime { get; set; }
    public string Subject { get; set; } = "";
    public string Time => StartTime is { } s ? DateTime.Today.Add(s).ToString("h:mm tt") + (EndTime is { } e ? " – " + DateTime.Today.Add(e).ToString("h:mm tt") : "") : "";
}

/// <summary>Read-only weekly routine (student portal, teacher portal, print).</summary>
public class RoutineGrid
{
    public List<RoutinePeriod> Periods { get; set; } = [];
    public List<RoutineSlot> Slots { get; set; } = [];
    /// <summary>Teacher view: cells show the class instead of the teacher.</summary>
    public bool TeacherView { get; set; }
    public string? Title { get; set; }
    public string? Sub { get; set; }
    /// <summary>Optional heading shown above the grid on screen (e.g. the shift).</summary>
    public string? Heading { get; set; }
    public RoutineSlot? At(int day, int period) => Slots.FirstOrDefault(s => s.DayNo == day && s.PeriodId == period);
}

/* ---------- leave management ---------- */
public class LeaveType
{
    public int LeaveTypeId { get; set; }
    public string Name { get; set; } = "";
    public int DaysPerYear { get; set; }
    public bool IsPaid { get; set; } = true;
    public bool IsActive { get; set; } = true;
    public int SortOrder { get; set; }
    public int Used { get; set; }
}

public class LeaveRequest
{
    public int LeaveId { get; set; }
    public string StaffId { get; set; } = "";
    public string StaffName { get; set; } = "";
    public string? Designation { get; set; }
    public int LeaveTypeId { get; set; }
    public string LeaveType { get; set; } = "";
    public bool IsPaid { get; set; }
    public DateTime FromDate { get; set; }
    public DateTime ToDate { get; set; }
    public int Days { get; set; }
    public string Reason { get; set; } = "";
    public string Status { get; set; } = "Pending";
    public bool IsSelf { get; set; }
    public string AppliedBy { get; set; } = "";
    public DateTime AppliedAt { get; set; }
    public string? ActionBy { get; set; }
    public DateTime? ActionAt { get; set; }
    public string? ActionNote { get; set; }
    public string Range => FromDate == ToDate ? FromDate.ToString("dd MMM yyyy") : FromDate.Year == ToDate.Year ? $"{FromDate:dd MMM} – {ToDate:dd MMM yyyy}" : $"{FromDate:dd MMM yyyy} – {ToDate:dd MMM yyyy}";
    public static string Tone(string s) => s switch { "Approved" => "success", "Rejected" => "danger", "Cancelled" => "secondary", _ => "warning" };
    public static string Icon(string s) => s switch { "Approved" => "bi-check-circle", "Rejected" => "bi-x-circle", "Cancelled" => "bi-slash-circle", _ => "bi-hourglass-split" };
}

public class LeaveBalance
{
    public string StaffId { get; set; } = "";
    public string StaffName { get; set; } = "";
    public string? Designation { get; set; }
    public int LeaveTypeId { get; set; }
    public string LeaveType { get; set; } = "";
    public int Quota { get; set; }
    public bool IsPaid { get; set; }
    public int Used { get; set; }
    public int Pending { get; set; }
    public int? Left => Quota > 0 ? Quota - Used : null;
}

public class LeavePreview
{
    public int Days { get; set; }
    public int Quota { get; set; }
    public int Used { get; set; }
    public int Pending { get; set; }
    public string? Overlap { get; set; }
}

public class LeaveStats
{
    public int Pending { get; set; }
    public int OnLeaveToday { get; set; }
    public int ApprovedDays { get; set; }
    public int Rejected { get; set; }
    public int Upcoming { get; set; }
}
