namespace SmsWeb.Data;

public class School
{
    public string Name { get; set; } = "";
    public string ShortName { get; set; } = "";
    public string Address { get; set; } = "";
    public string? Phone { get; set; }
    public string? Email { get; set; }
    public string? EIIN { get; set; }
    public int CurrentYear { get; set; }
    public string? ReceiptFooter { get; set; }
    /// <summary>School days of the week, e.g. "0,1,2,3,4" (0 = Sunday).</summary>
    public string SchoolDays { get; set; } = "0,1,2,3,4";
    /// <summary>Uploaded logo (/uploads/logo/...); null = the built-in logo.</summary>
    public string? LogoPath { get; set; }
}

/// <summary>An item of an admin-managed list (Settings): waiver reason or notice category.</summary>
public class LookupItem
{
    public const string WaiverReason = "WaiverReason", NoticeCategory = "NoticeCategory";
    public int ItemId { get; set; }
    public string Kind { get; set; } = "";
    public string Name { get; set; } = "";
    public int SortOrder { get; set; }
    public bool IsSystem { get; set; }
    public int Used { get; set; }
}

public class SectionItem
{
    public int SectionId { get; set; }
    public string Name { get; set; } = "";
    public int SortOrder { get; set; }
    public bool IsActive { get; set; } = true;
    public int Students { get; set; }
    public bool Used { get; set; }
}

public class Shift
{
    public int ShiftId { get; set; }
    public string Name { get; set; } = "";
    public bool IsActive { get; set; } = true;
    public int SortOrder { get; set; }
    public int Students { get; set; }
    public int Periods { get; set; }
    public TimeSpan? StartTime { get; set; }
    public TimeSpan? EndTime { get; set; }
}

public class ClassItem { public int ClassId { get; set; } public string Name { get; set; } = ""; public int SortOrder { get; set; } }

public class UserRow
{
    public int UserId { get; set; }
    public string Username { get; set; } = "";
    public string FullName { get; set; } = "";
    public string Role { get; set; } = "";
    public string? StaffId { get; set; }
    public string? Designation { get; set; }
    public bool IsActive { get; set; }
    /// <summary>Comma list of menu keys; null = every menu of the role.</summary>
    public string? MenuAccess { get; set; }
    /// <summary>Photo of the staff record linked to the login (shown in the panel header).</summary>
    public string? PhotoPath { get; set; }
    public DateTime? LastLoginAt { get; set; }
    public DateTime CreatedAt { get; set; }
}

public class StaffRow
{
    public string StaffId { get; set; } = "";
    public string Name { get; set; } = "";
    public string Designation { get; set; } = "";
    public string? Gender { get; set; }
    public string? Phone { get; set; }
    public string? Email { get; set; }
    public string? Subject { get; set; }
    public DateTime? JoinDate { get; set; }
    public decimal Salary { get; set; }
    /// <summary>Class-sections the staff member is class teacher of, e.g. "Class 5-A, Class 6-B".</summary>
    public string? ClassTeacherOf { get; set; }
    public string Status { get; set; } = "Active";
    public int SubjectCount { get; set; }
    public string? PhotoPath { get; set; }
    /// <summary>Optional remarks / comment about a teacher or principal.</summary>
    public string? Remarks { get; set; }
    /// <summary>Exams / degrees, e.g. "SSC, HSC, BSc, B.Ed".</summary>
    public string? Degrees { get; set; }
    public static readonly string[] Designations = ["Principal", "Assistant Principal", "Teacher", "Accountant", "Manager", "Peon", "Guard", "Other"];
    /// <summary>Designations that may carry remarks.</summary>
    public static bool Academic(string? d) => d is "Teacher" or "Principal" or "Assistant Principal";
}

public class StaffEducation
{
    public int EducationId { get; set; }
    public string StaffId { get; set; } = "";
    public string Degree { get; set; } = "";
    public string? Institute { get; set; }
    public string? Board { get; set; }
    public short? PassYear { get; set; }
    public string? Result { get; set; }
}

public class StudentRow
{
    public string StudentId { get; set; } = "";
    public string Name { get; set; } = "";
    public string Gender { get; set; } = "";
    public int ClassId { get; set; }
    public string ClassName { get; set; } = "";
    public int SortOrder { get; set; }
    public string Section { get; set; } = "";
    public int ShiftId { get; set; } = 1;
    public string? ShiftName { get; set; }
    public int Roll { get; set; }
    public string? Guardian { get; set; }
    public string? Phone { get; set; }
    public int SessionYear { get; set; }
    public string Status { get; set; } = "";
    public decimal Due { get; set; }
    public decimal Paid { get; set; }
    public string? Relation { get; set; }
    public string? InactiveReason { get; set; }
    public int? CategoryId { get; set; }
    public string Category { get; set; } = "General";
    public string? PhotoPath { get; set; }
    public string? FatherName { get; set; }
    public string? MotherName { get; set; }
}

public class Student
{
    public string? StudentId { get; set; }
    public string Name { get; set; } = "";
    public string Gender { get; set; } = "Male";
    public DateTime? DateOfBirth { get; set; }
    public string? BloodGroup { get; set; }
    public int ClassId { get; set; }
    public string ClassName { get; set; } = "";
    public string Section { get; set; } = "A";
    public int ShiftId { get; set; } = 1;
    public string? ShiftName { get; set; }
    public int? Roll { get; set; }
    public string? Guardian { get; set; }
    public string? Relation { get; set; } = "Father";
    public string? Phone { get; set; }
    public string? Email { get; set; }
    public string? Address { get; set; }
    public DateTime? AdmissionDate { get; set; }
    public int SessionYear { get; set; }
    public string Status { get; set; } = "Active";
    public string? InactiveReason { get; set; }
    public string? InactiveNote { get; set; }
    public DateTime? InactiveDate { get; set; }
    public string? FatherName { get; set; }
    public string? MotherName { get; set; }
    public int? CategoryId { get; set; }
    public string Category { get; set; } = "General";
    public string? PhotoPath { get; set; }
    public bool CustomMonths { get; set; }
    public int? AdmissionSession { get; set; }
    public string? ClassTeacher { get; set; }
}

public class FeeHead
{
    public int FeeHeadId { get; set; }
    public string Name { get; set; } = "";
    public string FeeType { get; set; } = "Monthly";
    public bool IsActive { get; set; } = true;
    public int SortOrder { get; set; }
    public int ClassCount { get; set; }
    public string? Code { get; set; }
    public string? Description { get; set; }
    public int DueDay { get; set; }
    public decimal LateFine { get; set; }
    public string? MonthCsv { get; set; }
    /// <summary>"1:2000,7:1000" – periodic month amounts set on the component (blank amount = set per class).</summary>
    public string? MonthAmountCsv { get; set; }
    public bool InUse { get; set; }
    public Dictionary<int, decimal> MonthAmounts => string.IsNullOrEmpty(MonthAmountCsv) ? [] : MonthAmountCsv.Split(',')
        .Select(p => p.Split(':')).Where(p => p.Length == 2 && p[1] != "").ToDictionary(p => int.Parse(p[0]), p => decimal.Parse(p[1], System.Globalization.CultureInfo.InvariantCulture));
    public List<int> Months => string.IsNullOrEmpty(MonthCsv) ? [] : MonthCsv.Split(',').Select(int.Parse).ToList();
    public string TypeKey => FeeType switch { "OneTime" => "onetime", "Periodic" => "periodic", "Adhoc" => "adhoc", _ => "monthly" };
}

public class StudentCategory { public int CategoryId { get; set; } public string Name { get; set; } = ""; public int SortOrder { get; set; } public int Students { get; set; } }

/// <summary>One fee rule. Scope: class (class default) / category (all classes) / classcat (one class + category).</summary>
public class FeeRule
{
    public string Scope { get; set; } = "class";
    public int FeeHeadId { get; set; }
    public int? ClassId { get; set; }
    public int? CategoryId { get; set; }
    public byte? FeeMonth { get; set; }
    public decimal? Amount { get; set; }
}

public class FeeStructureRow
{
    public int FeeHeadId { get; set; }
    public string? Code { get; set; }
    public string Name { get; set; } = "";
    public string FeeType { get; set; } = "";
    public byte? FeeMonth { get; set; }
    public decimal Amount { get; set; }
    public string Source { get; set; } = "";
    public decimal BaseAmount { get; set; }
    public string BaseSource { get; set; } = "";
    public decimal? Override { get; set; }
}

public class ClassFee { public int ClassId { get; set; } public int FeeHeadId { get; set; } public byte? FeeMonth { get; set; } public decimal Amount { get; set; } }

public class LedgerSummary { public decimal? Payable { get; set; } public decimal? Paid { get; set; } public decimal? Due { get; set; } public decimal? Advance { get; set; } }

public class LedgerLine
{
    public int StudentFeeId { get; set; }
    public int FeeHeadId { get; set; }
    public string FeeHead { get; set; } = "";
    public string FeeType { get; set; } = "";
    public int FeeYear { get; set; }
    public byte? FeeMonth { get; set; }
    public decimal Amount { get; set; }
    public decimal Paid { get; set; }
    public bool IsPaid { get; set; }
    public bool IsDue { get; set; }
    public string? ReceiptNo { get; set; }
    public string? Particulars { get; set; }
    public decimal Balance => Amount - Paid;
    public string Period => FeeMonth.HasValue ? $"{Fmt.Month(FeeMonth.Value)} {FeeYear}" : FeeYear.ToString();
}

public class ReceiptHeader
{
    public string ReceiptNo { get; set; } = "";
    public string StudentId { get; set; } = "";
    public string? StudentName { get; set; }
    public string? ClassName { get; set; }
    public string? Section { get; set; }
    public int Roll { get; set; }
    public string? Guardian { get; set; }
    public string? Phone { get; set; }
    public DateTime ReceiptDate { get; set; }
    public string Channel { get; set; } = "";
    public string? Reference { get; set; }
    public decimal SubTotal { get; set; }
    public decimal Waiver { get; set; }
    public string? WaiverReason { get; set; }
    public decimal Fine { get; set; }
    public decimal Total { get; set; }
    public string? Remarks { get; set; }
    public string CreatedBy { get; set; } = "";
    public bool IsVoid { get; set; }
    public string? VoidReason { get; set; }
    public string? VoidBy { get; set; }
    public DateTime? VoidAt { get; set; }
    public string? Heads { get; set; }
}

public class ReceiptLine
{
    public string FeeHead { get; set; } = "";
    public int FeeYear { get; set; }
    public byte? FeeMonth { get; set; }
    public string? Particulars { get; set; }
    public decimal Amount { get; set; }
}

public class CollectionRow
{
    public string ReceiptNo { get; set; } = "";
    public DateTime ReceiptDate { get; set; }
    public string StudentId { get; set; } = "";
    public string StudentName { get; set; } = "";
    public string ClassName { get; set; } = "";
    public string Section { get; set; } = "";
    public int Roll { get; set; }
    public string Channel { get; set; } = "";
    public string? Reference { get; set; }
    public decimal SubTotal { get; set; }
    public decimal Waiver { get; set; }
    public decimal Fine { get; set; }
    public decimal Total { get; set; }
    public string CreatedBy { get; set; } = "";
    public bool IsVoid { get; set; }
    public string? VoidReason { get; set; }
    public string? VoidBy { get; set; }
    public DateTime? VoidAt { get; set; }
}

public class DueRow
{
    public string StudentId { get; set; } = "";
    public string Name { get; set; } = "";
    public string ClassName { get; set; } = "";
    public string Section { get; set; } = "";
    public int Roll { get; set; }
    public string? Guardian { get; set; }
    public string? Phone { get; set; }
    public decimal Due { get; set; }
    public int DueMonths { get; set; }
    public DateTime DueFrom { get; set; }
}

/* ---------- exams ---------- */
public class SubjectRow
{
    public int SubjectId { get; set; }
    public int ClassId { get; set; }
    public string ClassName { get; set; } = "";
    public string Code { get; set; } = "";
    public string Name { get; set; } = "";
    public int SortOrder { get; set; }
    public string? TeacherStaffId { get; set; }
    public string? TeacherName { get; set; }
    public int Entered { get; set; }
    public int Students { get; set; }
}

public class Term
{
    public int TermId { get; set; }
    public string Name { get; set; } = "";
    public int ExamYear { get; set; }
    public DateTime? ExamDate { get; set; }
    public bool IsOpen { get; set; }
    public bool IsPublished { get; set; }
    public int SortOrder { get; set; }
    public int MarkCount { get; set; }
    public string? ClassCsv { get; set; }
    public string? ClassNames { get; set; }
    public int SheetsTotal { get; set; }
    public int SheetsDone { get; set; }
    public List<int> ClassIds => string.IsNullOrEmpty(ClassCsv) ? [] : ClassCsv.Split(',').Select(int.Parse).ToList();
    /// <summary>True when the term is held for this class (no class list = every class).</summary>
    public bool HeldFor(int classId) => string.IsNullOrEmpty(ClassCsv) || ClassIds.Contains(classId);
}

public class FullMarkRow
{
    public int SubjectId { get; set; }
    public string Code { get; set; } = "";
    public string Name { get; set; } = "";
    public string? TeacherStaffId { get; set; }
    public string? TeacherName { get; set; }
    public decimal FullMarks { get; set; }
    public decimal PassMarks { get; set; }
    public int Entered { get; set; }
    public int Students { get; set; }
}

public class MarkSheetHeader
{
    public int TermId { get; set; }
    public string TermName { get; set; } = "";
    public bool IsOpen { get; set; }
    public bool IsPublished { get; set; }
    public int SubjectId { get; set; }
    public string SubjectName { get; set; } = "";
    public int ClassId { get; set; }
    public string ClassName { get; set; } = "";
    public string? TeacherStaffId { get; set; }
    public string? TeacherName { get; set; }
    public decimal FullMarks { get; set; }
    public decimal PassMarks { get; set; }
    public DateTime? LastSavedAt { get; set; }
    public string? LastSavedBy { get; set; }
}

public class MarkSheetRow
{
    public string StudentId { get; set; } = "";
    public string Name { get; set; } = "";
    public string Section { get; set; } = "";
    public int Roll { get; set; }
    public decimal? Marks { get; set; }
    public bool IsAbsent { get; set; }
    public bool HasMark { get; set; }
}

public class ResultStudent
{
    public string StudentId { get; set; } = "";
    public string Name { get; set; } = "";
    public string Section { get; set; } = "";
    public int Roll { get; set; }
    public string? Guardian { get; set; }
    public string? Relation { get; set; }
    public int SessionYear { get; set; }
    public string ClassName { get; set; } = "";
    public string? ClassTeacher { get; set; }
}

public class MarkRow
{
    public int SubjectId { get; set; }
    public string StudentId { get; set; } = "";
    public decimal? Marks { get; set; }
    public bool IsAbsent { get; set; }
}

public class DashboardKpi
{
    public int ActiveStudents { get; set; }
    public int ActiveStaff { get; set; }
    public decimal TodayCollection { get; set; }
    public int TodayReceipts { get; set; }
    public decimal MonthCollection { get; set; }
    public decimal YearCollection { get; set; }
    public decimal TotalDue { get; set; }
    public int DueStudents { get; set; }
}
public class MonthAmount { public int Month { get; set; } public decimal Amount { get; set; } }
public class RecentReceipt
{
    public string ReceiptNo { get; set; } = "";
    public DateTime ReceiptDate { get; set; }
    public string StudentId { get; set; } = "";
    public string StudentName { get; set; } = "";
    public string ClassName { get; set; } = "";
    public string Section { get; set; } = "";
    public string Channel { get; set; } = "";
    public decimal Total { get; set; }
    public bool IsVoid { get; set; }
}
public class ClassDue { public string ClassName { get; set; } = ""; public int SortOrder { get; set; } public int Students { get; set; } public decimal Due { get; set; } }
public class ChannelAmount { public string Channel { get; set; } = ""; public decimal Amount { get; set; } public int Receipts { get; set; } }
