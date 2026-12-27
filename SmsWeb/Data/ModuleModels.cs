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
    public int Students { get; set; }
    public int Marked { get; set; }
    public int Present { get; set; }
    public int Absent { get; set; }
    public string? ClassTeacher { get; set; }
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
