using System.Data;
using Dapper;
using Microsoft.Data.SqlClient;

namespace SmsWeb.Data;

/// <summary>Thin Dapper wrapper. Every call runs a stored procedure.</summary>
public class Db(IConfiguration config)
{
    private readonly string _cs = config.GetConnectionString("Sms")
        ?? throw new InvalidOperationException("Connection string 'Sms' is missing.");

    public SqlConnection Open() => new(_cs);

    public async Task<List<T>> List<T>(string sp, object? args = null)
    {
        await using var c = Open();
        return (await c.QueryAsync<T>(sp, args, commandType: CommandType.StoredProcedure)).ToList();
    }

    public async Task<T?> One<T>(string sp, object? args = null)
    {
        await using var c = Open();
        return await c.QueryFirstOrDefaultAsync<T>(sp, args, commandType: CommandType.StoredProcedure);
    }

    public async Task Exec(string sp, object? args = null)
    {
        await using var c = Open();
        await c.ExecuteAsync(sp, args, commandType: CommandType.StoredProcedure);
    }

    /// <summary>Runs a procedure that returns several result sets.</summary>
    public async Task<T> Multi<T>(string sp, object? args, Func<SqlMapper.GridReader, Task<T>> read)
    {
        await using var c = Open();
        await using var g = await c.QueryMultipleAsync(sp, args, commandType: CommandType.StoredProcedure);
        return await read(g);
    }

    public static SqlMapper.ICustomQueryParameter IdList(IEnumerable<int> ids)
    {
        var t = new DataTable();
        t.Columns.Add("Id", typeof(int));
        foreach (var id in ids.Distinct()) t.Rows.Add(id);
        return t.AsTableValuedParameter("dbo.IdList");
    }

    public static SqlMapper.ICustomQueryParameter MarkList(IEnumerable<(string StudentId, decimal? Marks, bool IsAbsent)> rows)
    {
        var t = new DataTable();
        t.Columns.Add("StudentId", typeof(string));
        t.Columns.Add("Marks", typeof(decimal));
        t.Columns.Add("IsAbsent", typeof(bool));
        foreach (var r in rows) t.Rows.Add(r.StudentId, r.Marks.HasValue ? r.Marks.Value : DBNull.Value, r.IsAbsent);
        return t.AsTableValuedParameter("dbo.MarkList");
    }

    public static SqlMapper.ICustomQueryParameter AttList(IEnumerable<(string Id, string Status, TimeSpan? InTime)> rows)
    {
        var t = new DataTable();
        t.Columns.Add("Id", typeof(string));
        t.Columns.Add("Status", typeof(string));
        t.Columns.Add("InTime", typeof(TimeSpan));
        foreach (var r in rows.DistinctBy(r => r.Id)) t.Rows.Add(r.Id, r.Status, r.InTime.HasValue ? r.InTime.Value : DBNull.Value);
        return t.AsTableValuedParameter("dbo.AttList");
    }

    public static SqlMapper.ICustomQueryParameter SalaryList(IEnumerable<(string StaffId, decimal Bonus, decimal Deduction, string? Note)> rows)
    {
        var t = new DataTable();
        t.Columns.Add("StaffId", typeof(string));
        t.Columns.Add("Bonus", typeof(decimal));
        t.Columns.Add("Deduction", typeof(decimal));
        t.Columns.Add("Note", typeof(string));
        foreach (var r in rows.DistinctBy(r => r.StaffId)) t.Rows.Add(r.StaffId, r.Bonus, r.Deduction, (object?)r.Note ?? DBNull.Value);
        return t.AsTableValuedParameter("dbo.SalaryList");
    }

    public static SqlMapper.ICustomQueryParameter MonthList(IEnumerable<int> months)
    {
        var t = new DataTable();
        t.Columns.Add("Mo", typeof(byte));
        foreach (var m in months.Where(m => m is >= 1 and <= 12).Distinct()) t.Rows.Add((byte)m);
        return t.AsTableValuedParameter("dbo.MonthList");
    }

    public static SqlMapper.ICustomQueryParameter MonthAmountList(IEnumerable<(int Month, decimal? Amount)> rows)
    {
        var t = new DataTable();
        t.Columns.Add("Mo", typeof(byte));
        t.Columns.Add("Amount", typeof(decimal));
        foreach (var r in rows.Where(r => r.Month is >= 1 and <= 12).DistinctBy(r => r.Month)) t.Rows.Add((byte)r.Month, (object?)r.Amount ?? DBNull.Value);
        return t.AsTableValuedParameter("dbo.MonthAmountList");
    }

    public static SqlMapper.ICustomQueryParameter FeeOverrideList(IEnumerable<(int FeeHeadId, decimal Amount)> rows)
    {
        var t = new DataTable();
        t.Columns.Add("FeeHeadId", typeof(int));
        t.Columns.Add("Amount", typeof(decimal));
        foreach (var r in rows.GroupBy(r => r.FeeHeadId).Select(g => g.Last())) t.Rows.Add(r.FeeHeadId, r.Amount);
        return t.AsTableValuedParameter("dbo.FeeOverrideList");
    }

    public static SqlMapper.ICustomQueryParameter SpecialPayList(IEnumerable<(string StaffId, decimal Amount, string? Remarks)> rows)
    {
        var t = new DataTable();
        t.Columns.Add("StaffId", typeof(string));
        t.Columns.Add("Amount", typeof(decimal));
        t.Columns.Add("Remarks", typeof(string));
        foreach (var r in rows.DistinctBy(r => r.StaffId)) t.Rows.Add(r.StaffId, r.Amount, (object?)r.Remarks ?? DBNull.Value);
        return t.AsTableValuedParameter("dbo.SpecialPayList");
    }

    public static SqlMapper.ICustomQueryParameter RoutineSlotList(IEnumerable<RoutineSlot> rows)
    {
        var t = new DataTable();
        t.Columns.Add("DayNo", typeof(byte));
        t.Columns.Add("PeriodId", typeof(int));
        t.Columns.Add("SubjectId", typeof(int));
        t.Columns.Add("TeacherStaffId", typeof(string));
        t.Columns.Add("Room", typeof(string));
        foreach (var r in rows.DistinctBy(r => (r.DayNo, r.PeriodId)))
            t.Rows.Add((byte)r.DayNo, r.PeriodId, (object?)r.SubjectId ?? DBNull.Value, (object?)r.TeacherStaffId ?? DBNull.Value, (object?)r.Room ?? DBNull.Value);
        return t.AsTableValuedParameter("dbo.RoutineSlotList");
    }

    public static SqlMapper.ICustomQueryParameter NoticeExamList(IEnumerable<NoticeExamRow> rows)
    {
        var t = new DataTable();
        t.Columns.Add("RowNo", typeof(int));
        t.Columns.Add("ExamDate", typeof(DateTime));
        t.Columns.Add("StartTime", typeof(TimeSpan));
        t.Columns.Add("EndTime", typeof(TimeSpan));
        t.Columns.Add("Subject", typeof(string));
        int n = 0;
        foreach (var r in rows) t.Rows.Add(++n, r.ExamDate, (object?)r.StartTime ?? DBNull.Value, (object?)r.EndTime ?? DBNull.Value, r.Subject);
        return t.AsTableValuedParameter("dbo.NoticeExamList");
    }

    public static SqlMapper.ICustomQueryParameter AdhocLineList(IEnumerable<(string StudentId, decimal Amount, string? Particulars)> rows)
    {
        var t = new DataTable();
        t.Columns.Add("StudentId", typeof(string));
        t.Columns.Add("Amount", typeof(decimal));
        t.Columns.Add("Particulars", typeof(string));
        foreach (var r in rows.GroupBy(r => r.StudentId).Select(g => g.Last())) t.Rows.Add(r.StudentId, r.Amount, (object?)r.Particulars ?? DBNull.Value);
        return t.AsTableValuedParameter("dbo.AdhocLineList");
    }

    public static SqlMapper.ICustomQueryParameter FeeRuleList(IEnumerable<FeeRule> rows)
    {
        var t = new DataTable();
        t.Columns.Add("Scope", typeof(string));
        t.Columns.Add("FeeHeadId", typeof(int));
        t.Columns.Add("ClassId", typeof(int));
        t.Columns.Add("CategoryId", typeof(int));
        t.Columns.Add("FeeMonth", typeof(byte));
        t.Columns.Add("Amount", typeof(decimal));
        foreach (var r in rows)
            t.Rows.Add(r.Scope, r.FeeHeadId, (object?)r.ClassId ?? DBNull.Value, (object?)r.CategoryId ?? DBNull.Value, (object?)r.FeeMonth ?? DBNull.Value, (object?)r.Amount ?? DBNull.Value);
        return t.AsTableValuedParameter("dbo.FeeRuleList");
    }

    /// <summary>Message of a business-rule error raised by a procedure with THROW 5xxxx, otherwise null.</summary>
    public static string? UserMessage(Exception ex) =>
        ex is SqlException s && s.Number >= 50000 ? s.Message : null;
}
