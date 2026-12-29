/* =========================================================================
   Olympious SMS – procedures for salary, expenditure, holidays, attendance,
   payable months, promotion and the related reports.
   Safe to re-run: every object uses CREATE OR ALTER.
   ========================================================================= */
SET NOCOUNT ON;
GO

/* ---------- calendar helpers ---------- */
/* 1 when the date is not one of the school days set in School.SchoolDays (0 = Sunday; independent of SET DATEFIRST; 1900-01-07 was a Sunday). */
CREATE OR ALTER FUNCTION dbo.fn_IsWeekend (@d DATE) RETURNS BIT AS
BEGIN
    DECLARE @dow CHAR(1) = CAST(DATEDIFF(DAY, '19000107', @d) % 7 AS CHAR(1));
    DECLARE @days VARCHAR(20) = ISNULL((SELECT SchoolDays FROM dbo.School WHERE SchoolId = 1), '0,1,2,3,4');
    RETURN CASE WHEN CHARINDEX(@dow, @days) > 0 THEN 0 ELSE 1 END;
END
GO
/* Why a date is not a school day ('' = school day). */
CREATE OR ALTER FUNCTION dbo.fn_OffReason (@d DATE) RETURNS NVARCHAR(120) AS
BEGIN
    DECLARE @t NVARCHAR(100) = (SELECT Title FROM dbo.Holiday WHERE HolidayDate = @d);
    RETURN CASE WHEN @t IS NOT NULL THEN @t WHEN dbo.fn_IsWeekend(@d) = 1 THEN N'Weekend' ELSE N'' END;
END
GO
/* School days (not weekend, not holiday) between two dates, never past today. */
CREATE OR ALTER FUNCTION dbo.fn_SchoolDays (@From DATE, @To DATE) RETURNS TABLE AS RETURN
    WITH n AS (SELECT TOP (DATEDIFF(DAY, @From, CASE WHEN @To > CAST(GETDATE() AS DATE) THEN CAST(GETDATE() AS DATE) ELSE @To END) + 1)
                      DATEADD(DAY, ROW_NUMBER() OVER (ORDER BY (SELECT 1)) - 1, @From) AS D
               FROM sys.all_objects a CROSS JOIN sys.all_objects b)
    SELECT n.D FROM n WHERE dbo.fn_IsWeekend(n.D) = 0 AND NOT EXISTS (SELECT 1 FROM dbo.Holiday h WHERE h.HolidayDate = n.D);
GO

/* ---------- salary revisions ---------- */
/* Basic salary in effect on a date: the revision with the latest effective date on or before it. */
CREATE OR ALTER FUNCTION dbo.fn_SalaryOn (@StaffId VARCHAR(10), @d DATE) RETURNS DECIMAL(12,2) AS
BEGIN
    RETURN (SELECT TOP 1 Amount FROM dbo.StaffSalary WHERE StaffId = @StaffId AND EffectiveDate <= @d ORDER BY EffectiveDate DESC);
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_StaffSalary_List @StaffId VARCHAR(10) AS
BEGIN
    SET NOCOUNT ON;
    SELECT StaffSalaryId, StaffId, Amount, EffectiveDate, Note, CreatedBy, CreatedAt FROM dbo.StaffSalary WHERE StaffId = @StaffId ORDER BY EffectiveDate DESC;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_StaffSalary_Sync @StaffId VARCHAR(10) AS
BEGIN
    SET NOCOUNT ON;
    UPDATE dbo.Staff SET Salary = ISNULL(dbo.fn_SalaryOn(@StaffId, CAST(GETDATE() AS DATE)),
                                         (SELECT TOP 1 Amount FROM dbo.StaffSalary WHERE StaffId = @StaffId ORDER BY EffectiveDate)) WHERE StaffId = @StaffId;
END
GO
/* Add a salary revision (e.g. annual increment from 1 July). Months already paid keep what was paid. */
CREATE OR ALTER PROCEDURE dbo.usp_StaffSalary_Add @StaffId VARCHAR(10), @Amount DECIMAL(12,2), @EffectiveDate DATE, @Note NVARCHAR(150) = NULL, @By NVARCHAR(100) = NULL AS
BEGIN
    SET NOCOUNT ON;
    IF @Amount <= 0 THROW 50100, 'Salary must be more than zero.', 1;
    IF @EffectiveDate IS NULL THROW 50101, 'Choose the date the salary takes effect.', 1;
    IF EXISTS (SELECT 1 FROM dbo.StaffSalary WHERE StaffId = @StaffId AND EffectiveDate = @EffectiveDate)
        UPDATE dbo.StaffSalary SET Amount = @Amount, Note = @Note, CreatedBy = @By, CreatedAt = SYSDATETIME() WHERE StaffId = @StaffId AND EffectiveDate = @EffectiveDate;
    ELSE
        INSERT dbo.StaffSalary (StaffId, Amount, EffectiveDate, Note, CreatedBy) VALUES (@StaffId, @Amount, @EffectiveDate, @Note, @By);
    EXEC dbo.usp_StaffSalary_Sync @StaffId;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_StaffSalary_Delete @StaffSalaryId INT AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @sid VARCHAR(10) = (SELECT StaffId FROM dbo.StaffSalary WHERE StaffSalaryId = @StaffSalaryId);
    IF (SELECT COUNT(*) FROM dbo.StaffSalary WHERE StaffId = @sid) <= 1 THROW 50102, 'The only salary of a staff member cannot be removed.', 1;
    DELETE dbo.StaffSalary WHERE StaffSalaryId = @StaffSalaryId;
    EXEC dbo.usp_StaffSalary_Sync @sid;
END
GO

/* ---------- expenditure ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_ExpenseCategory_List AS
BEGIN
    SET NOCOUNT ON;
    SELECT CategoryId, Name, IsSystem, SortOrder FROM dbo.ExpenseCategory ORDER BY SortOrder, Name;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_ExpenseCategory_Save @Name NVARCHAR(50) AS
BEGIN
    SET NOCOUNT ON;
    SET @Name = LTRIM(RTRIM(@Name));
    IF ISNULL(@Name, '') = '' THROW 50110, 'Enter a category name.', 1;
    IF EXISTS (SELECT 1 FROM dbo.ExpenseCategory WHERE Name = @Name) THROW 50111, 'This category already exists.', 1;
    INSERT dbo.ExpenseCategory (Name, SortOrder) VALUES (@Name, 100);
    SELECT SCOPE_IDENTITY() AS CategoryId;
END
GO
/* Next expense number for a year, e.g. EXP-2026-0042. Call inside a transaction. */
CREATE OR ALTER PROCEDURE dbo.usp_Expense_NextId @Year INT, @ExpenseId VARCHAR(20) OUTPUT AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @p VARCHAR(9) = 'EXP-' + CAST(@Year AS VARCHAR(4)) + '-';
    DECLARE @n INT = ISNULL((SELECT MAX(CAST(SUBSTRING(ExpenseId, 10, 10) AS INT)) FROM dbo.Expense WITH (UPDLOCK, HOLDLOCK) WHERE ExpenseId LIKE @p + '%'), 0) + 1;
    SET @ExpenseId = @p + RIGHT('000' + CAST(@n AS VARCHAR(10)), CASE WHEN @n > 9999 THEN LEN(@n) ELSE 4 END);
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Expense_List @From DATE, @To DATE, @CategoryId INT = NULL, @Type VARCHAR(10) = NULL, @IncludeVoid BIT = 0 AS
BEGIN
    SET NOCOUNT ON;
    SELECT e.ExpenseId, e.ExpenseDate, e.CategoryId, c.Name AS Category, e.Amount, e.Remarks, e.Channel, e.Voucher, e.IsAuto, e.CreatedBy, e.CreatedAt, e.EditedAt,
           e.IsVoid, e.VoidReason, e.VoidBy, e.VoidAt, sp.SalaryPaymentId, sp.PayYear, sp.PayMonth
    FROM dbo.Expense e JOIN dbo.ExpenseCategory c ON c.CategoryId = e.CategoryId
    LEFT JOIN dbo.SalaryPayment sp ON sp.ExpenseId = e.ExpenseId
    WHERE e.ExpenseDate BETWEEN @From AND @To AND (@CategoryId IS NULL OR e.CategoryId = @CategoryId)
      AND (@Type IS NULL OR (@Type = 'auto' AND e.IsAuto = 1) OR (@Type = 'manual' AND e.IsAuto = 0))
      AND (@IncludeVoid = 1 OR e.IsVoid = 0)
    ORDER BY e.ExpenseDate DESC, e.ExpenseId DESC;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Expense_Summary AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @t DATE = CAST(GETDATE() AS DATE), @y INT = (SELECT CurrentYear FROM dbo.School WHERE SchoolId = 1);
    SELECT ISNULL(SUM(CASE WHEN e.ExpenseDate = @t THEN e.Amount END), 0) AS Today,
           COUNT(CASE WHEN e.ExpenseDate = @t THEN 1 END) AS TodayCount,
           ISNULL(SUM(CASE WHEN YEAR(e.ExpenseDate) = YEAR(@t) AND MONTH(e.ExpenseDate) = MONTH(@t) THEN e.Amount END), 0) AS Month,
           ISNULL(SUM(CASE WHEN YEAR(e.ExpenseDate) = @y AND c.IsSystem = 1 THEN e.Amount END), 0) AS SalaryYear,
           ISNULL(SUM(CASE WHEN YEAR(e.ExpenseDate) = @y THEN e.Amount END), 0) AS Year,
           COUNT(CASE WHEN YEAR(e.ExpenseDate) = @y THEN 1 END) AS YearCount
    FROM dbo.Expense e JOIN dbo.ExpenseCategory c ON c.CategoryId = e.CategoryId WHERE e.IsVoid = 0;
    SELECT TOP 40 Remarks FROM dbo.Expense WHERE IsAuto = 0 AND IsVoid = 0 GROUP BY Remarks ORDER BY MAX(ExpenseDate) DESC;
END
GO
/* Add or edit a manual expense (salary expenses are posted only by Salary Payment). */
CREATE OR ALTER PROCEDURE dbo.usp_Expense_Save
    @ExpenseId VARCHAR(20) = NULL, @ExpenseDate DATE, @CategoryId INT, @Amount DECIMAL(12,2), @Remarks NVARCHAR(250),
    @Channel NVARCHAR(20) = 'Cash', @Voucher NVARCHAR(50) = NULL, @By NVARCHAR(100) = NULL
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF @Amount IS NULL OR @Amount < 1 OR @Amount <> ROUND(@Amount, 0) THROW 50120, 'Amount must be a whole number of at least 1.', 1;
    IF ISNULL(LTRIM(@Remarks), '') = '' THROW 50121, 'Write what the money was spent on.', 1;
    IF @ExpenseDate > CAST(GETDATE() AS DATE) THROW 50122, 'The date cannot be in the future.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.ExpenseCategory WHERE CategoryId = @CategoryId) THROW 50128, 'Choose an expense category.', 1;
    IF EXISTS (SELECT 1 FROM dbo.ExpenseCategory WHERE CategoryId = @CategoryId AND IsSystem = 1) THROW 50123, 'Pay salary from Salary Payment.', 1;
    IF @ExpenseId IS NULL
    BEGIN
        BEGIN TRAN;
        DECLARE @y INT = YEAR(@ExpenseDate);
        EXEC dbo.usp_Expense_NextId @y, @ExpenseId OUTPUT;
        INSERT dbo.Expense (ExpenseId, ExpenseDate, CategoryId, Amount, Remarks, Channel, Voucher, CreatedBy)
        VALUES (@ExpenseId, @ExpenseDate, @CategoryId, @Amount, LTRIM(RTRIM(@Remarks)), @Channel, NULLIF(@Voucher, ''), @By);
        COMMIT;
    END
    ELSE
    BEGIN
        IF EXISTS (SELECT 1 FROM dbo.Expense WHERE ExpenseId = @ExpenseId AND (IsAuto = 1 OR IsVoid = 1)) THROW 50124, 'A salary or void expense cannot be edited.', 1;
        UPDATE dbo.Expense SET ExpenseDate = @ExpenseDate, CategoryId = @CategoryId, Amount = @Amount, Remarks = LTRIM(RTRIM(@Remarks)), Channel = @Channel,
               Voucher = NULLIF(@Voucher, ''), EditedAt = SYSDATETIME() WHERE ExpenseId = @ExpenseId;
    END
    SELECT @ExpenseId AS ExpenseId;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Expense_Void @ExpenseId VARCHAR(20), @Reason NVARCHAR(200), @By NVARCHAR(100) AS
BEGIN
    SET NOCOUNT ON;
    IF ISNULL(@Reason, '') = '' THROW 50125, 'Give a reason for voiding.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Expense WHERE ExpenseId = @ExpenseId AND IsAuto = 1) THROW 50126, 'This expense was posted automatically. Reverse it from Salary Payment (Unpay) or Special Payment (Void).', 1;
    UPDATE dbo.Expense SET IsVoid = 1, VoidReason = @Reason, VoidBy = @By, VoidAt = SYSDATETIME() WHERE ExpenseId = @ExpenseId AND IsVoid = 0;
    IF @@ROWCOUNT = 0 THROW 50127, 'Expense not found or already void.', 1;
END
GO

/* ---------- salary payment ---------- */
/* Staff for one month with the salary in effect at month end, and the payment if already paid. */
CREATE OR ALTER PROCEDURE dbo.usp_Salary_Month @Year INT, @Month INT, @Designation NVARCHAR(40) = NULL AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @end DATE = EOMONTH(DATEFROMPARTS(@Year, @Month, 1));
    SELECT st.StaffId, st.Name, st.Designation, st.Subject, st.Status,
           dbo.fn_SalaryOn(st.StaffId, @end) AS Basic,
           (SELECT TOP 1 EffectiveDate FROM dbo.StaffSalary x WHERE x.StaffId = st.StaffId AND x.EffectiveDate <= @end ORDER BY x.EffectiveDate DESC) AS EffectiveDate,
           p.SalaryPaymentId, p.Basic AS PaidBasic, p.Bonus, p.Deduction, p.Net, p.Note, p.PayDate, p.Channel, p.Voucher, p.ExpenseId, p.PaidBy
    FROM dbo.Staff st
    LEFT JOIN dbo.SalaryPayment p ON p.StaffId = st.StaffId AND p.PayYear = @Year AND p.PayMonth = @Month AND p.IsVoid = 0
    WHERE (@Designation IS NULL OR st.Designation = @Designation)
      AND ISNULL(st.JoinDate, '19000101') <= @end
      AND (p.SalaryPaymentId IS NOT NULL OR (st.Status = 'Active' AND dbo.fn_SalaryOn(st.StaffId, @end) IS NOT NULL))
    ORDER BY st.StaffId;
END
GO
/* Pay salary of one month for several staff. Each payment also posts an expense (category Salary). */
CREATE OR ALTER PROCEDURE dbo.usp_Salary_Pay
    @Year INT, @Month INT, @PayDate DATE, @Channel NVARCHAR(20), @Voucher NVARCHAR(50) = NULL, @By NVARCHAR(100), @Rows dbo.SalaryList READONLY
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @end DATE = EOMONTH(DATEFROMPARTS(@Year, @Month, 1));
    IF NOT EXISTS (SELECT 1 FROM @Rows) THROW 50130, 'Select staff to pay.', 1;
    IF @PayDate IS NULL OR @PayDate > CAST(GETDATE() AS DATE) THROW 50131, 'Choose a valid payment date (not in the future).', 1;
    IF EXISTS (SELECT 1 FROM @Rows WHERE Bonus < 0 OR Deduction < 0) THROW 50132, 'Bonus and deduction cannot be negative.', 1;
    DECLARE @bad NVARCHAR(100) = (SELECT TOP 1 st.Name FROM @Rows r JOIN dbo.Staff st ON st.StaffId = r.StaffId
                                   WHERE ISNULL(dbo.fn_SalaryOn(r.StaffId, @end), 0) + r.Bonus - r.Deduction <= 0);
    IF @bad IS NOT NULL BEGIN DECLARE @m NVARCHAR(200) = N'Net pay of ' + @bad + N' must be above 0.'; THROW 50133, @m, 1; END
    DECLARE @cat INT = (SELECT TOP 1 CategoryId FROM dbo.ExpenseCategory WHERE IsSystem = 1 ORDER BY CASE WHEN Name = N'Salary' THEN 0 ELSE 1 END, SortOrder);
    DECLARE @label NVARCHAR(20) = LEFT(DATENAME(MONTH, DATEFROMPARTS(@Year, @Month, 1)), 3) + N' ' + CAST(@Year AS NVARCHAR(4));
    DECLARE @done TABLE (SalaryPaymentId INT, ExpenseId VARCHAR(20), Net DECIMAL(12,2));
    BEGIN TRAN;
    DECLARE @sid VARCHAR(10), @bonus DECIMAL(12,2), @ded DECIMAL(12,2), @note NVARCHAR(150), @basic DECIMAL(12,2), @eid VARCHAR(20), @y INT = YEAR(@PayDate);
    DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
        SELECT r.StaffId, r.Bonus, r.Deduction, NULLIF(LTRIM(r.Note), '') FROM @Rows r
        WHERE NOT EXISTS (SELECT 1 FROM dbo.SalaryPayment p WHERE p.StaffId = r.StaffId AND p.PayYear = @Year AND p.PayMonth = @Month AND p.IsVoid = 0);
    OPEN cur; FETCH NEXT FROM cur INTO @sid, @bonus, @ded, @note;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @basic = dbo.fn_SalaryOn(@sid, @end);
        EXEC dbo.usp_Expense_NextId @y, @eid OUTPUT;
        INSERT dbo.Expense (ExpenseId, ExpenseDate, CategoryId, Amount, Remarks, Channel, Voucher, IsAuto, CreatedBy)
        SELECT @eid, @PayDate, @cat, @basic + @bonus - @ded,
               N'Salary ' + @label + N' – ' + st.Name + N' (' + st.Designation + N')' + ISNULL(N' · ' + @note, N''), @Channel, NULLIF(@Voucher, ''), 1, @By
        FROM dbo.Staff st WHERE st.StaffId = @sid;
        INSERT dbo.SalaryPayment (StaffId, PayYear, PayMonth, Basic, Bonus, Deduction, Note, PayDate, Channel, Voucher, ExpenseId, PaidBy)
        OUTPUT inserted.SalaryPaymentId, inserted.ExpenseId, inserted.Net INTO @done
        VALUES (@sid, @Year, @Month, @basic, @bonus, @ded, @note, @PayDate, @Channel, NULLIF(@Voucher, ''), @eid, @By);
        FETCH NEXT FROM cur INTO @sid, @bonus, @ded, @note;
    END
    CLOSE cur; DEALLOCATE cur;
    COMMIT;
    SELECT COUNT(*) AS Paid, ISNULL(SUM(Net), 0) AS Total, MIN(ExpenseId) AS FirstExpense, MAX(ExpenseId) AS LastExpense FROM @done;
END
GO
/* Unpay a salary paid by mistake: the payment and its expense are voided; the month shows unpaid again. */
CREATE OR ALTER PROCEDURE dbo.usp_Salary_Unpay @SalaryPaymentId INT, @Reason NVARCHAR(200), @By NVARCHAR(100) AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF ISNULL(@Reason, '') = '' THROW 50135, 'Give a reason.', 1;
    BEGIN TRAN;
    UPDATE dbo.SalaryPayment SET IsVoid = 1, VoidReason = @Reason, VoidBy = @By, VoidAt = SYSDATETIME() WHERE SalaryPaymentId = @SalaryPaymentId AND IsVoid = 0;
    IF @@ROWCOUNT = 0 BEGIN ROLLBACK; THROW 50136, 'Payment not found or already reversed.', 1; END
    UPDATE e SET IsVoid = 1, VoidReason = @Reason, VoidBy = @By, VoidAt = SYSDATETIME()
    FROM dbo.Expense e JOIN dbo.SalaryPayment p ON p.ExpenseId = e.ExpenseId WHERE p.SalaryPaymentId = @SalaryPaymentId;
    COMMIT;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Salary_Get @SalaryPaymentId INT AS
BEGIN
    SET NOCOUNT ON;
    SELECT p.SalaryPaymentId, p.StaffId, st.Name, st.Designation, st.Subject, st.Phone, p.PayYear, p.PayMonth, p.Basic, p.Bonus, p.Deduction, p.Net, p.Note,
           p.PayDate, p.Channel, p.Voucher, p.ExpenseId, p.PaidBy, p.IsVoid, p.VoidReason, p.VoidBy, p.VoidAt
    FROM dbo.SalaryPayment p JOIN dbo.Staff st ON st.StaffId = p.StaffId WHERE p.SalaryPaymentId = @SalaryPaymentId;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Salary_ListByStaff @StaffId VARCHAR(10), @Year INT = NULL AS
BEGIN
    SET NOCOUNT ON;
    SELECT p.SalaryPaymentId, p.StaffId, st.Name, st.Designation, st.Subject, st.Phone, p.PayYear, p.PayMonth, p.Basic, p.Bonus, p.Deduction, p.Net, p.Note,
           p.PayDate, p.Channel, p.Voucher, p.ExpenseId, p.PaidBy, p.IsVoid, p.VoidReason, p.VoidBy, p.VoidAt
    FROM dbo.SalaryPayment p JOIN dbo.Staff st ON st.StaffId = p.StaffId
    WHERE p.StaffId = @StaffId AND (@Year IS NULL OR p.PayYear = @Year)
    ORDER BY p.PayYear DESC, p.PayMonth DESC, p.IsVoid;
END
GO

/* ---------- holidays ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_Holiday_List @Year INT AS
BEGIN
    SET NOCOUNT ON;
    SELECT HolidayDate, Title, HolidayType, CreatedBy FROM dbo.Holiday WHERE YEAR(HolidayDate) = @Year ORDER BY HolidayDate;
END
GO
/* Add a holiday for a date or a range (weekends inside a range are skipped). @OldDate moves an edited holiday. */
CREATE OR ALTER PROCEDURE dbo.usp_Holiday_Save @From DATE, @To DATE = NULL, @Title NVARCHAR(100), @HolidayType NVARCHAR(30), @OldDate DATE = NULL, @By NVARCHAR(100) = NULL AS
BEGIN
    SET NOCOUNT ON;
    IF ISNULL(LTRIM(@Title), '') = '' THROW 50140, 'Enter the holiday name.', 1;
    IF @From IS NULL THROW 50141, 'Choose a date.', 1;
    IF @To IS NOT NULL AND @To < @From THROW 50142, '"To" is before "From".', 1;
    IF @To IS NULL OR @To = @From SET @To = NULL;
    IF @To IS NOT NULL AND DATEDIFF(DAY, @From, @To) > 120 THROW 50143, 'A holiday range can be at most 120 days.', 1;
    BEGIN TRAN;
    IF @OldDate IS NOT NULL AND @OldDate <> @From DELETE dbo.Holiday WHERE HolidayDate = @OldDate;
    ;WITH n AS (SELECT TOP (DATEDIFF(DAY, @From, ISNULL(@To, @From)) + 1) DATEADD(DAY, ROW_NUMBER() OVER (ORDER BY (SELECT 1)) - 1, @From) AS D FROM sys.all_objects)
    MERGE dbo.Holiday AS t
    USING (SELECT D FROM n WHERE @To IS NULL OR dbo.fn_IsWeekend(D) = 0) AS s ON t.HolidayDate = s.D
    WHEN MATCHED THEN UPDATE SET Title = LTRIM(RTRIM(@Title)), HolidayType = @HolidayType, CreatedBy = @By
    WHEN NOT MATCHED THEN INSERT (HolidayDate, Title, HolidayType, CreatedBy) VALUES (s.D, LTRIM(RTRIM(@Title)), @HolidayType, @By);
    SELECT @@ROWCOUNT AS Days;
    COMMIT;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Holiday_Delete @From DATE, @To DATE = NULL, @Title NVARCHAR(100) = NULL AS
BEGIN
    SET NOCOUNT ON;
    DELETE dbo.Holiday WHERE HolidayDate BETWEEN @From AND ISNULL(@To, @From) AND (@Title IS NULL OR Title = @Title);
END
GO

/* ---------- student attendance ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_StudentAtt_Sheet @AttDate DATE, @ClassId INT, @Section NVARCHAR(30), @ShiftId INT = 1 AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @y INT = (SELECT CurrentYear FROM dbo.School WHERE SchoolId = 1);
    SELECT dbo.fn_OffReason(@AttDate) AS OffReason, MAX(a.MarkedBy) AS TakenBy, MAX(a.MarkedAt) AS TakenAt, COUNT(a.StudentId) AS Marked,
           (SELECT st.Name FROM dbo.ClassTeacher ct JOIN dbo.Staff st ON st.StaffId = ct.StaffId WHERE ct.ClassId = @ClassId AND ct.Section = @Section AND ct.ShiftId = @ShiftId) AS ClassTeacher
    FROM dbo.StudentAttendance a JOIN dbo.Student s ON s.StudentId = a.StudentId AND s.ShiftId = @ShiftId
    WHERE a.AttDate = @AttDate AND a.ClassId = @ClassId AND a.Section = @Section;
    /* absences of the last 30 days, counted once for the whole class */
    SELECT s.StudentId, s.Name, s.Roll, s.Gender, a.Status, ISNULL(ab.Absent30, 0) AS Absent30
    FROM dbo.Student s LEFT JOIN dbo.StudentAttendance a ON a.AttDate = @AttDate AND a.StudentId = s.StudentId
    LEFT JOIN (SELECT x.StudentId, COUNT(*) AS Absent30 FROM dbo.StudentAttendance x
               WHERE x.StudentId IN (SELECT StudentId FROM dbo.Student WHERE ClassId = @ClassId AND Section = @Section AND ShiftId = @ShiftId) AND x.Status = 'A' AND x.AttDate BETWEEN DATEADD(DAY, -30, @AttDate) AND @AttDate
               GROUP BY x.StudentId) ab ON ab.StudentId = s.StudentId
    WHERE s.ClassId = @ClassId AND s.Section = @Section AND s.ShiftId = @ShiftId AND s.Status = 'Active' AND s.SessionYear = @y AND s.AdmissionDate <= @AttDate
    ORDER BY s.Roll;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_StudentAtt_Save @AttDate DATE, @ClassId INT, @Section NVARCHAR(30), @Rows dbo.AttList READONLY, @By NVARCHAR(100), @ShiftId INT = 1 AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF @AttDate > CAST(GETDATE() AS DATE) THROW 50150, 'Attendance cannot be taken for a future date.', 1;
    DECLARE @off NVARCHAR(120) = dbo.fn_OffReason(@AttDate);
    IF @off <> N'' BEGIN DECLARE @m NVARCHAR(200) = N'No attendance on an off day: ' + @off + N'.'; THROW 50151, @m, 1; END
    IF EXISTS (SELECT 1 FROM @Rows WHERE Status NOT IN ('P','A','L','V')) THROW 50152, 'Unknown attendance status.', 1;
    BEGIN TRAN;
    DELETE a FROM dbo.StudentAttendance a JOIN dbo.Student s ON s.StudentId = a.StudentId AND s.ShiftId = @ShiftId
    WHERE a.AttDate = @AttDate AND a.ClassId = @ClassId AND a.Section = @Section;
    INSERT dbo.StudentAttendance (AttDate, StudentId, ClassId, Section, Status, MarkedBy)
    SELECT @AttDate, r.Id, @ClassId, @Section, r.Status, @By FROM @Rows r
    JOIN dbo.Student s ON s.StudentId = r.Id AND s.ClassId = @ClassId AND s.Section = @Section AND s.ShiftId = @ShiftId;
    COMMIT;
    SELECT SUM(CASE WHEN a.Status = 'P' THEN 1 ELSE 0 END) AS P, SUM(CASE WHEN a.Status = 'A' THEN 1 ELSE 0 END) AS A,
           SUM(CASE WHEN a.Status = 'L' THEN 1 ELSE 0 END) AS L, SUM(CASE WHEN a.Status = 'V' THEN 1 ELSE 0 END) AS V
    FROM dbo.StudentAttendance a JOIN dbo.Student s ON s.StudentId = a.StudentId AND s.ShiftId = @ShiftId
    WHERE a.AttDate = @AttDate AND a.ClassId = @ClassId AND a.Section = @Section;
END
GO
/* One student's attendance in a month (student portal calendar). */
CREATE OR ALTER PROCEDURE dbo.usp_StudentAtt_Month @StudentId VARCHAR(10), @Year INT, @Month INT AS
BEGIN
    SET NOCOUNT ON;
    SELECT AttDate, Status FROM dbo.StudentAttendance
    WHERE StudentId = @StudentId AND AttDate BETWEEN DATEFROMPARTS(@Year, @Month, 1) AND EOMONTH(DATEFROMPARTS(@Year, @Month, 1)) ORDER BY AttDate;
    SELECT HolidayDate, Title, HolidayType FROM dbo.Holiday WHERE YEAR(HolidayDate) = @Year AND MONTH(HolidayDate) = @Month;
END
GO
/* Attendance summary per student for a class-section and a date range. */
CREATE OR ALTER PROCEDURE dbo.usp_Report_StudentAtt @ClassId INT = NULL, @Section NVARCHAR(30) = NULL, @From DATE, @To DATE, @StudentId VARCHAR(10) = NULL AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @y INT = (SELECT CurrentYear FROM dbo.School WHERE SchoolId = 1);
    DECLARE @days INT = (SELECT COUNT(*) FROM dbo.fn_SchoolDays(@From, @To));
    SELECT s.StudentId, s.Name, c.Name AS ClassName, s.Section, s.Roll, @days AS SchoolDays,
           COUNT(a.StudentId) AS Taken,
           SUM(CASE WHEN a.Status = 'P' THEN 1 ELSE 0 END) AS P, SUM(CASE WHEN a.Status = 'A' THEN 1 ELSE 0 END) AS A,
           SUM(CASE WHEN a.Status = 'L' THEN 1 ELSE 0 END) AS L, SUM(CASE WHEN a.Status = 'V' THEN 1 ELSE 0 END) AS V
    FROM dbo.Student s JOIN dbo.Class c ON c.ClassId = s.ClassId
    LEFT JOIN dbo.StudentAttendance a ON a.StudentId = s.StudentId AND a.AttDate BETWEEN @From AND @To
    WHERE s.Status = 'Active' AND s.SessionYear = @y AND (@ClassId IS NULL OR s.ClassId = @ClassId) AND (@Section IS NULL OR s.Section = @Section)
      AND (@StudentId IS NULL OR s.StudentId = @StudentId)
    GROUP BY s.StudentId, s.Name, c.Name, c.SortOrder, s.Section, s.Roll
    ORDER BY c.SortOrder, s.Section, s.Roll;
END
GO
/* Today's attendance per class-section (dashboard and attendance page overview). */
CREATE OR ALTER PROCEDURE dbo.usp_StudentAtt_Overview @AttDate DATE AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @y INT = (SELECT CurrentYear FROM dbo.School WHERE SchoolId = 1), @off NVARCHAR(120) = dbo.fn_OffReason(@AttDate);
    /* count per class-section first (one pass over the day's attendance), then add names */
    WITH g AS (
        SELECT s.ClassId, s.Section, s.ShiftId, COUNT(*) AS Students, COUNT(a.StudentId) AS Marked,
               SUM(CASE WHEN a.Status IN ('P','L') THEN 1 ELSE 0 END) AS Present, SUM(CASE WHEN a.Status = 'A' THEN 1 ELSE 0 END) AS Absent
        FROM dbo.Student s LEFT JOIN dbo.StudentAttendance a ON a.AttDate = @AttDate AND a.StudentId = s.StudentId
        WHERE s.Status = 'Active' AND s.SessionYear = @y
        GROUP BY s.ClassId, s.Section, s.ShiftId)
    SELECT c.ClassId, c.Name AS ClassName, c.SortOrder, g.Section, g.ShiftId, sh.Name AS ShiftName, g.Students, g.Marked, g.Present, g.Absent, ct.Name AS ClassTeacher, @off AS OffReason
    FROM g JOIN dbo.Class c ON c.ClassId = g.ClassId JOIN dbo.Shift sh ON sh.ShiftId = g.ShiftId
    LEFT JOIN dbo.ClassTeacher cth ON cth.ClassId = g.ClassId AND cth.Section = g.Section AND cth.ShiftId = g.ShiftId LEFT JOIN dbo.Staff ct ON ct.StaffId = cth.StaffId
    ORDER BY sh.SortOrder, c.SortOrder, g.Section;
END
GO

/* ---------- staff attendance ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_StaffAtt_Sheet @AttDate DATE AS
BEGIN
    SET NOCOUNT ON;
    SELECT dbo.fn_OffReason(@AttDate) AS OffReason, MAX(MarkedBy) AS TakenBy, MAX(MarkedAt) AS TakenAt, COUNT(*) AS Marked
    FROM dbo.StaffAttendance WHERE AttDate = @AttDate;
    SELECT st.StaffId, st.Name, st.Designation, a.Status, a.InTime, ISNULL(a.IsSelf, 0) AS IsSelf
    FROM dbo.Staff st LEFT JOIN dbo.StaffAttendance a ON a.AttDate = @AttDate AND a.StaffId = st.StaffId
    WHERE st.Status = 'Active' AND ISNULL(st.JoinDate, '19000101') <= @AttDate
    ORDER BY st.StaffId;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_StaffAtt_Save @AttDate DATE, @Rows dbo.AttList READONLY, @By NVARCHAR(100) AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF @AttDate > CAST(GETDATE() AS DATE) THROW 50155, 'Attendance cannot be taken for a future date.', 1;
    DECLARE @off NVARCHAR(120) = dbo.fn_OffReason(@AttDate);
    IF @off <> N'' BEGIN DECLARE @m NVARCHAR(200) = N'No attendance on an off day: ' + @off + N'.'; THROW 50156, @m, 1; END
    BEGIN TRAN;
    /* a self check-in stays marked as such only while nothing about it changed */
    MERGE dbo.StaffAttendance AS t
    USING (SELECT r.Id, r.Status, CASE WHEN r.Status IN ('P','L') THEN r.InTime END AS InTime FROM @Rows r JOIN dbo.Staff st ON st.StaffId = r.Id) AS s
      ON t.AttDate = @AttDate AND t.StaffId = s.Id
    WHEN MATCHED AND (t.Status <> s.Status OR ISNULL(t.InTime, '00:00') <> ISNULL(s.InTime, '00:00')) THEN
        UPDATE SET Status = s.Status, InTime = s.InTime, IsSelf = 0, MarkedBy = @By, MarkedAt = SYSDATETIME()
    WHEN NOT MATCHED THEN INSERT (AttDate, StaffId, Status, InTime, MarkedBy) VALUES (@AttDate, s.Id, s.Status, s.InTime, @By);
    COMMIT;
END
GO
/* Teacher's own check-in for today: Present, or Late after 08:00. */
CREATE OR ALTER PROCEDURE dbo.usp_StaffAtt_CheckIn @StaffId VARCHAR(10), @By NVARCHAR(100) AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @d DATE = CAST(GETDATE() AS DATE), @t TIME(0) = CAST(GETDATE() AS TIME(0));
    DECLARE @off NVARCHAR(120) = dbo.fn_OffReason(@d);
    IF @off <> N'' BEGIN DECLARE @m NVARCHAR(200) = N'Today is not a school day: ' + @off + N'.'; THROW 50157, @m, 1; END
    IF EXISTS (SELECT 1 FROM dbo.StaffAttendance WHERE AttDate = @d AND StaffId = @StaffId) THROW 50158, 'Your attendance for today is already recorded.', 1;
    INSERT dbo.StaffAttendance (AttDate, StaffId, Status, InTime, IsSelf, MarkedBy)
    VALUES (@d, @StaffId, CASE WHEN @t > '08:00' THEN 'L' ELSE 'P' END, @t, 1, @By);
    SELECT Status, InTime FROM dbo.StaffAttendance WHERE AttDate = @d AND StaffId = @StaffId;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_StaffAtt_Month @StaffId VARCHAR(10), @Year INT, @Month INT AS
BEGIN
    SET NOCOUNT ON;
    SELECT AttDate, Status, InTime, IsSelf FROM dbo.StaffAttendance
    WHERE StaffId = @StaffId AND AttDate BETWEEN DATEFROMPARTS(@Year, @Month, 1) AND EOMONTH(DATEFROMPARTS(@Year, @Month, 1)) ORDER BY AttDate;
    SELECT HolidayDate, Title, HolidayType FROM dbo.Holiday WHERE YEAR(HolidayDate) = @Year AND MONTH(HolidayDate) = @Month;
    SELECT dbo.fn_OffReason(CAST(GETDATE() AS DATE)) AS TodayOff,
           (SELECT Status FROM dbo.StaffAttendance WHERE StaffId = @StaffId AND AttDate = CAST(GETDATE() AS DATE)) AS TodayStatus,
           (SELECT InTime FROM dbo.StaffAttendance WHERE StaffId = @StaffId AND AttDate = CAST(GETDATE() AS DATE)) AS TodayIn;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Report_StaffAtt @From DATE, @To DATE AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @days INT = (SELECT COUNT(*) FROM dbo.fn_SchoolDays(@From, @To));
    SELECT st.StaffId, st.Name, st.Designation, @days AS SchoolDays, COUNT(a.StaffId) AS Taken,
           SUM(CASE WHEN a.Status = 'P' THEN 1 ELSE 0 END) AS P, SUM(CASE WHEN a.Status = 'A' THEN 1 ELSE 0 END) AS A,
           SUM(CASE WHEN a.Status = 'L' THEN 1 ELSE 0 END) AS L, SUM(CASE WHEN a.Status = 'V' THEN 1 ELSE 0 END) AS V,
           SUM(CASE WHEN a.IsSelf = 1 THEN 1 ELSE 0 END) AS SelfCheckIns
    FROM dbo.Staff st LEFT JOIN dbo.StaffAttendance a ON a.StaffId = st.StaffId AND a.AttDate BETWEEN @From AND @To
    WHERE st.Status = 'Active'
    GROUP BY st.StaffId, st.Name, st.Designation ORDER BY st.StaffId;
END
GO

/* ---------- payable months ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_PayableMonth_List AS
BEGIN
    SET NOCOUNT ON;
    SELECT ClassId, FeeMonth FROM dbo.ClassPayableMonth ORDER BY ClassId, FeeMonth;
    SELECT s.StudentId, s.Name, s.ClassId, s.Section, s.Roll, STUFF((SELECT ',' + CAST(FeeMonth AS VARCHAR(2)) FROM dbo.StudentPayableMonth p WHERE p.StudentId = s.StudentId ORDER BY FeeMonth FOR XML PATH('')), 1, 1, '') AS Months
    FROM dbo.Student s WHERE s.CustomMonths = 1 AND s.Status = 'Active' ORDER BY s.ClassId, s.Section, s.Roll;
END
GO
/* Set the payable months of a class (or of every class) and re-sync the monthly charges of its students. */
CREATE OR ALTER PROCEDURE dbo.usp_PayableMonth_Save @ClassId INT = NULL, @Months dbo.MonthList READONLY AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF NOT EXISTS (SELECT 1 FROM @Months) THROW 50160, 'Choose at least one payable month.', 1;
    BEGIN TRAN;
    DELETE dbo.ClassPayableMonth WHERE @ClassId IS NULL OR ClassId = @ClassId;
    INSERT dbo.ClassPayableMonth (ClassId, FeeMonth) SELECT c.ClassId, m.Mo FROM dbo.Class c CROSS JOIN @Months m WHERE @ClassId IS NULL OR c.ClassId = @ClassId;
    DECLARE @id VARCHAR(10);
    DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT StudentId FROM dbo.Student WHERE Status = 'Active' AND CustomMonths = 0 AND (@ClassId IS NULL OR ClassId = @ClassId);
    OPEN cur; FETCH NEXT FROM cur INTO @id;
    WHILE @@FETCH_STATUS = 0 BEGIN EXEC dbo.usp_Fee_EnsureStudentFees @id; FETCH NEXT FROM cur INTO @id; END
    CLOSE cur; DEALLOCATE cur;
    COMMIT;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Student_PayableMonths @StudentId VARCHAR(10) AS
BEGIN
    SET NOCOUNT ON;
    SELECT s.CustomMonths, STUFF((SELECT ',' + CAST(m.FeeMonth AS VARCHAR(2)) FROM (
               SELECT FeeMonth FROM dbo.StudentPayableMonth WHERE StudentId = s.StudentId AND s.CustomMonths = 1
               UNION ALL SELECT FeeMonth FROM dbo.ClassPayableMonth WHERE ClassId = s.ClassId AND s.CustomMonths = 0) m ORDER BY m.FeeMonth FOR XML PATH('')), 1, 1, '') AS Months
    FROM dbo.Student s WHERE s.StudentId = @StudentId;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Student_SetPayableMonths @StudentId VARCHAR(10), @Custom BIT, @Months dbo.MonthList READONLY AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF @Custom = 1 AND NOT EXISTS (SELECT 1 FROM @Months) THROW 50161, 'Choose at least one payable month.', 1;
    BEGIN TRAN;
    DELETE dbo.StudentPayableMonth WHERE StudentId = @StudentId;
    IF @Custom = 1 INSERT dbo.StudentPayableMonth (StudentId, FeeMonth) SELECT @StudentId, Mo FROM @Months;
    UPDATE dbo.Student SET CustomMonths = @Custom WHERE StudentId = @StudentId;
    EXEC dbo.usp_Fee_EnsureStudentFees @StudentId;
    COMMIT;
END
GO

/* ---------- promotion ---------- */
/* Students who were in a class in the running session: still there, already promoted, or inactive. */
CREATE OR ALTER PROCEDURE dbo.usp_Promotion_List @ClassId INT, @Section NVARCHAR(30) = NULL AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @y INT = (SELECT CurrentYear FROM dbo.School WHERE SchoolId = 1);
    SELECT s.StudentId, s.Name, s.Gender, ISNULL(h.Section, s.Section) AS Section, ISNULL(h.Roll, s.Roll) AS Roll, s.Status, s.InactiveReason, s.SessionYear,
           h.Outcome, h.ToClassId, tc.Name AS ToClassName, h.CreatedAt AS PromotedAt, h.OverrideReason,
           ISNULL((SELECT SUM(v.Amount - v.Paid) FROM dbo.vw_StudentFee v WHERE v.StudentId = s.StudentId AND v.IsDue = 1 AND v.FeeYear <= @y), 0) AS Due
    FROM dbo.Student s
    LEFT JOIN dbo.StudentHistory h ON h.StudentId = s.StudentId AND h.SessionYear = @y
    LEFT JOIN dbo.Class tc ON tc.ClassId = h.ToClassId
    WHERE ((h.StudentId IS NOT NULL AND h.ClassId = @ClassId) OR (h.StudentId IS NULL AND s.ClassId = @ClassId AND s.SessionYear <= @y))
      AND (@Section IS NULL OR ISNULL(h.Section, s.Section) = @Section)
    ORDER BY ISNULL(h.Section, s.Section), ISNULL(h.Roll, s.Roll);
END
GO
/* Promote one student to the next session (or mark Class 10 completed). Dues block promotion unless overridden. */
CREATE OR ALTER PROCEDURE dbo.usp_Student_Promote @StudentId VARCHAR(10), @ToClassId INT = NULL, @OverrideReason NVARCHAR(200) = NULL, @By NVARCHAR(100) AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @y INT = (SELECT CurrentYear FROM dbo.School WHERE SchoolId = 1);
    DECLARE @cls INT, @sec NVARCHAR(30), @roll INT, @sess INT, @status NVARCHAR(10);
    SELECT @cls = ClassId, @sec = Section, @roll = Roll, @sess = SessionYear, @status = Status FROM dbo.Student WHERE StudentId = @StudentId;
    IF @cls IS NULL THROW 50170, 'Student not found.', 1;
    IF @status <> 'Active' THROW 50171, 'Only active students can be promoted.', 1;
    IF @sess > @y OR EXISTS (SELECT 1 FROM dbo.StudentHistory WHERE StudentId = @StudentId AND SessionYear = @sess) THROW 50172, 'This student is already promoted.', 1;
    DECLARE @due DECIMAL(12,2) = ISNULL((SELECT SUM(Amount - Paid) FROM dbo.vw_StudentFee WHERE StudentId = @StudentId AND IsDue = 1), 0);
    IF @due > 0 AND ISNULL(LTRIM(@OverrideReason), '') = ''
    BEGIN DECLARE @m NVARCHAR(200) = N'Due pending (' + FORMAT(@due, 'N0') + N' Tk). Collect it or give an override reason.'; THROW 50173, @m, 1; END
    IF @ToClassId IS NOT NULL AND (SELECT SortOrder FROM dbo.Class WHERE ClassId = @ToClassId) <= (SELECT SortOrder FROM dbo.Class WHERE ClassId = @cls)
        THROW 50174, 'Promote to a higher class.', 1;
    BEGIN TRAN;
    INSERT dbo.StudentHistory (StudentId, SessionYear, ClassId, Section, Roll, Outcome, ToClassId, DueAtPromotion, OverrideReason, CreatedBy)
    VALUES (@StudentId, @sess, @cls, @sec, @roll, CASE WHEN @ToClassId IS NULL THEN 'Completed' ELSE 'Promoted' END, @ToClassId, @due, NULLIF(@OverrideReason, ''), @By);
    IF @ToClassId IS NULL
        UPDATE dbo.Student SET Status = 'Inactive', InactiveReason = N'Completed ' + (SELECT Name FROM dbo.Class WHERE ClassId = @cls) + N' · ' + CAST(@sess AS NVARCHAR(4))
        WHERE StudentId = @StudentId;
    ELSE
    BEGIN
        /* same section; next free roll if the old roll is taken in the new class */
        DECLARE @newRoll INT = CASE WHEN EXISTS (SELECT 1 FROM dbo.Student WHERE ClassId = @ToClassId AND Section = @sec AND SessionYear = @sess + 1 AND Roll = @roll AND Status = 'Active')
                                    THEN (SELECT ISNULL(MAX(Roll), 0) + 1 FROM dbo.Student WHERE ClassId = @ToClassId AND Section = @sec AND SessionYear = @sess + 1) ELSE @roll END;
        UPDATE dbo.Student SET ClassId = @ToClassId, Roll = @newRoll, SessionYear = @sess + 1, CustomMonths = 0 WHERE StudentId = @StudentId;
        DELETE dbo.StudentPayableMonth WHERE StudentId = @StudentId;
        EXEC dbo.usp_Fee_EnsureStudentFees @StudentId;          -- next session's charges (shown as advance until then)
    END
    COMMIT;
END
GO
/* Undo a promotion made by mistake (only while nothing was collected for the new session). */
CREATE OR ALTER PROCEDURE dbo.usp_Student_UndoPromotion @StudentId VARCHAR(10) AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @y INT = (SELECT CurrentYear FROM dbo.School WHERE SchoolId = 1);
    DECLARE @cls INT, @sec NVARCHAR(30), @roll INT, @out NVARCHAR(20);
    SELECT @cls = ClassId, @sec = Section, @roll = Roll, @out = Outcome FROM dbo.StudentHistory WHERE StudentId = @StudentId AND SessionYear = @y;
    IF @cls IS NULL THROW 50175, 'No promotion to undo for this session.', 1;
    IF EXISTS (SELECT 1 FROM dbo.StudentFee sf JOIN dbo.ReceiptItem ri ON ri.StudentFeeId = sf.StudentFeeId WHERE sf.StudentId = @StudentId AND sf.FeeYear > @y)
        THROW 50176, 'Fees of the new session were already collected; void those receipts first.', 1;
    BEGIN TRAN;
    DELETE dbo.StudentFee WHERE StudentId = @StudentId AND FeeYear > @y;
    UPDATE dbo.Student SET ClassId = @cls, Section = @sec, Roll = @roll, SessionYear = @y, Status = 'Active', InactiveReason = NULL WHERE StudentId = @StudentId;
    DELETE dbo.StudentHistory WHERE StudentId = @StudentId AND SessionYear = @y;
    COMMIT;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Report_Promotion @Year INT AS
BEGIN
    SET NOCOUNT ON;
    SELECT h.StudentId, s.Name, fc.Name AS FromClass, fc.SortOrder, h.Section, h.Roll, h.Outcome, tc.Name AS ToClass, h.DueAtPromotion, h.OverrideReason, h.CreatedBy, h.CreatedAt
    FROM dbo.StudentHistory h JOIN dbo.Student s ON s.StudentId = h.StudentId JOIN dbo.Class fc ON fc.ClassId = h.ClassId LEFT JOIN dbo.Class tc ON tc.ClassId = h.ToClassId
    WHERE h.SessionYear = @Year ORDER BY fc.SortOrder, h.Section, h.Roll;
END
GO
/* Sessions a student has a class for (latest first) – used for past result cards. */
CREATE OR ALTER PROCEDURE dbo.usp_Student_Years @StudentId VARCHAR(10) AS
BEGIN
    SET NOCOUNT ON;
    SELECT y.SessionYear, y.ClassId, c.Name AS ClassName, y.Section, y.Roll, y.IsCurrent, y.Outcome, y.OverrideReason, y.PromotedAt, y.DueAtPromotion
    FROM (SELECT SessionYear, ClassId, Section, Roll, CAST(1 AS BIT) AS IsCurrent, CAST(NULL AS NVARCHAR(20)) AS Outcome, CAST(NULL AS NVARCHAR(200)) AS OverrideReason,
                 CAST(NULL AS DATETIME2(0)) AS PromotedAt, CAST(0 AS DECIMAL(12,2)) AS DueAtPromotion
          FROM dbo.Student s WHERE StudentId = @StudentId AND NOT EXISTS (SELECT 1 FROM dbo.StudentHistory h WHERE h.StudentId = s.StudentId AND h.SessionYear = s.SessionYear)
          UNION ALL SELECT SessionYear, ClassId, Section, Roll, 0, Outcome, OverrideReason, CreatedAt, DueAtPromotion FROM dbo.StudentHistory WHERE StudentId = @StudentId) y
    JOIN dbo.Class c ON c.ClassId = y.ClassId ORDER BY y.SessionYear DESC, y.IsCurrent;
END
GO

/* ---------- finance reports ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_Report_IncomeExpense @Year INT AS
BEGIN
    SET NOCOUNT ON;
    ;WITH m AS (SELECT TOP 12 ROW_NUMBER() OVER (ORDER BY (SELECT 1)) AS Mo FROM sys.objects)
    SELECT m.Mo AS [Month],
           ISNULL((SELECT SUM(Total) FROM dbo.Receipt WHERE IsVoid = 0 AND YEAR(ReceiptDate) = @Year AND MONTH(ReceiptDate) = m.Mo), 0) AS Income,
           ISNULL((SELECT SUM(e.Amount) FROM dbo.Expense e JOIN dbo.ExpenseCategory c ON c.CategoryId = e.CategoryId AND c.IsSystem = 1
                   WHERE e.IsVoid = 0 AND YEAR(e.ExpenseDate) = @Year AND MONTH(e.ExpenseDate) = m.Mo), 0) AS Salary,
           ISNULL((SELECT SUM(e.Amount) FROM dbo.Expense e JOIN dbo.ExpenseCategory c ON c.CategoryId = e.CategoryId AND c.IsSystem = 0
                   WHERE e.IsVoid = 0 AND YEAR(e.ExpenseDate) = @Year AND MONTH(e.ExpenseDate) = m.Mo), 0) AS OtherExpense
    FROM m ORDER BY m.Mo;
    SELECT c.Name AS Category, SUM(e.Amount) AS Amount, COUNT(*) AS Entries
    FROM dbo.Expense e JOIN dbo.ExpenseCategory c ON c.CategoryId = e.CategoryId
    WHERE e.IsVoid = 0 AND YEAR(e.ExpenseDate) = @Year GROUP BY c.Name ORDER BY Amount DESC;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Report_Salary @Year INT AS
BEGIN
    SET NOCOUNT ON;
    SELECT st.StaffId, st.Name, st.Designation, st.Status, st.Salary, p.PayMonth, p.Net, p.SalaryPaymentId
    FROM dbo.Staff st LEFT JOIN dbo.SalaryPayment p ON p.StaffId = st.StaffId AND p.PayYear = @Year AND p.IsVoid = 0
    WHERE st.Status = 'Active' OR p.SalaryPaymentId IS NOT NULL
    ORDER BY st.StaffId, p.PayMonth;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Report_Waiver @From DATE, @To DATE AS
BEGIN
    SET NOCOUNT ON;
    SELECT r.ReceiptNo, r.ReceiptDate, r.StudentId, s.Name AS StudentName, c.Name AS ClassName, s.Section, r.SubTotal, r.Waiver, r.WaiverReason, r.Total, r.CreatedBy
    FROM dbo.Receipt r JOIN dbo.Student s ON s.StudentId = r.StudentId JOIN dbo.Class c ON c.ClassId = s.ClassId
    WHERE r.IsVoid = 0 AND r.Waiver > 0 AND CAST(r.ReceiptDate AS DATE) BETWEEN @From AND @To
    ORDER BY r.ReceiptDate DESC;
END
GO
/* Everything reversed: void receipts, unpaid salaries and void expenses. */
CREATE OR ALTER PROCEDURE dbo.usp_Report_Void @From DATE, @To DATE AS
BEGIN
    SET NOCOUNT ON;
    SELECT * FROM (
        SELECT 'Receipt' AS Kind, r.ReceiptNo AS Ref, s.Name + ' (' + r.StudentId + ')' AS Party, r.Total AS Amount, CAST(r.ReceiptDate AS DATE) AS EntryDate,
               r.VoidReason AS Reason, r.VoidBy, r.VoidAt, '/Receipt/' + r.ReceiptNo AS Link, CAST(NULL AS NVARCHAR(250)) AS Detail
        FROM dbo.Receipt r JOIN dbo.Student s ON s.StudentId = r.StudentId WHERE r.IsVoid = 1
        UNION ALL
        SELECT 'Salary', ISNULL(p.ExpenseId, CAST(p.SalaryPaymentId AS VARCHAR(20))), st.Name + ' (' + p.StaffId + ')', p.Net, p.PayDate,
               p.VoidReason, p.VoidBy, p.VoidAt, '/Admin/Salary/Payslip?id=' + CAST(p.SalaryPaymentId AS VARCHAR(10)),
               'Salary ' + LEFT(DATENAME(MONTH, DATEFROMPARTS(p.PayYear, p.PayMonth, 1)), 3) + ' ' + CAST(p.PayYear AS VARCHAR(4))
        FROM dbo.SalaryPayment p JOIN dbo.Staff st ON st.StaffId = p.StaffId WHERE p.IsVoid = 1
        UNION ALL
        SELECT 'Special', sp.VoucherNo, st.Name + ' (' + sp.StaffId + ')', sp.Amount, sp.PayDate,
               sp.VoidReason, sp.VoidBy, sp.VoidAt, '/Admin/Salary/Special/Slip?id=' + CAST(sp.SpecialPaymentId AS VARCHAR(10)), h.Name + ISNULL(' · ' + sp.Remarks, '')
        FROM dbo.SpecialPayment sp JOIN dbo.Staff st ON st.StaffId = sp.StaffId JOIN dbo.SpecialPayHead h ON h.HeadId = sp.HeadId WHERE sp.IsVoid = 1
        UNION ALL
        SELECT 'Expense', e.ExpenseId, c.Name, e.Amount, e.ExpenseDate, e.VoidReason, e.VoidBy, e.VoidAt, NULL, e.Remarks
        FROM dbo.Expense e JOIN dbo.ExpenseCategory c ON c.CategoryId = e.CategoryId WHERE e.IsVoid = 1 AND e.IsAuto = 0
    ) x WHERE CAST(x.VoidAt AS DATE) BETWEEN @From AND @To
    ORDER BY x.VoidAt DESC;
END
GO
/* Extra dashboard figures: spending, salary status and today's attendance. */
CREATE OR ALTER PROCEDURE dbo.usp_Dashboard_Accounts AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @t DATE = CAST(GETDATE() AS DATE), @y INT = (SELECT CurrentYear FROM dbo.School WHERE SchoolId = 1);
    DECLARE @pm DATE = DATEADD(MONTH, -1, DATEFROMPARTS(YEAR(@t), MONTH(@t), 1));      -- salary of last month is paid in this month
    SELECT ISNULL((SELECT SUM(Amount) FROM dbo.Expense WHERE IsVoid = 0 AND YEAR(ExpenseDate) = YEAR(@t) AND MONTH(ExpenseDate) = MONTH(@t)), 0) AS MonthExpense,
           ISNULL((SELECT SUM(Amount) FROM dbo.Expense WHERE IsVoid = 0 AND YEAR(ExpenseDate) = @y), 0) AS YearExpense,
           YEAR(@pm) AS SalaryYear, MONTH(@pm) AS SalaryMonth,
           (SELECT COUNT(*) FROM dbo.Staff st WHERE st.Status = 'Active' AND ISNULL(st.JoinDate, '19000101') <= EOMONTH(@pm)
              AND NOT EXISTS (SELECT 1 FROM dbo.SalaryPayment p WHERE p.StaffId = st.StaffId AND p.PayYear = YEAR(@pm) AND p.PayMonth = MONTH(@pm) AND p.IsVoid = 0)) AS SalaryUnpaid,
           dbo.fn_OffReason(@t) AS TodayOff,
           (SELECT COUNT(*) FROM dbo.StudentAttendance WHERE AttDate = @t AND Status IN ('P','L')) AS StudentsPresent,
           (SELECT COUNT(*) FROM dbo.StudentAttendance WHERE AttDate = @t) AS StudentsMarked,
           (SELECT COUNT(*) FROM dbo.StaffAttendance WHERE AttDate = @t AND Status IN ('P','L')) AS StaffPresent,
           (SELECT TOP 1 Title FROM dbo.Holiday WHERE HolidayDate > @t ORDER BY HolidayDate) AS NextHoliday,
           (SELECT TOP 1 HolidayDate FROM dbo.Holiday WHERE HolidayDate > @t ORDER BY HolidayDate) AS NextHolidayDate;
END
GO

/* ---------- fee configuration (template: Class-wise Default / Class + Category / By Category) ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_StudentCategory_List AS
BEGIN
    SET NOCOUNT ON;
    SELECT c.CategoryId, c.Name, c.SortOrder, (SELECT COUNT(*) FROM dbo.Student s WHERE s.CategoryId = c.CategoryId AND s.Status = 'Active') AS Students
    FROM dbo.StudentCategory c ORDER BY c.SortOrder, c.CategoryId;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_StudentCategory_Save @CategoryId INT = NULL, @Name NVARCHAR(40) AS
BEGIN
    SET NOCOUNT ON;
    SET @Name = LTRIM(RTRIM(@Name));
    IF ISNULL(@Name, '') = '' THROW 50060, 'Enter a category name.', 1;
    IF EXISTS (SELECT 1 FROM dbo.StudentCategory WHERE Name = @Name AND CategoryId <> ISNULL(@CategoryId, 0)) THROW 50061, 'This category already exists.', 1;
    IF @CategoryId IS NULL INSERT dbo.StudentCategory (Name, SortOrder) VALUES (@Name, (SELECT ISNULL(MAX(SortOrder), 0) + 1 FROM dbo.StudentCategory));
    ELSE UPDATE dbo.StudentCategory SET Name = @Name WHERE CategoryId = @CategoryId;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_StudentCategory_Delete @CategoryId INT AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM dbo.Student WHERE CategoryId = @CategoryId) THROW 50062, 'Students are in this category. Move them to another category first.', 1;
    IF (SELECT MIN(SortOrder) FROM dbo.StudentCategory) = (SELECT SortOrder FROM dbo.StudentCategory WHERE CategoryId = @CategoryId)
        THROW 50063, 'The first (default) category cannot be removed.', 1;
    DELETE dbo.CategoryFee WHERE CategoryId = @CategoryId;
    DELETE dbo.StudentCategory WHERE CategoryId = @CategoryId;
END
GO
/* All rules in one list: Scope class / category / classcat */
CREATE OR ALTER PROCEDURE dbo.usp_FeeRule_List AS
BEGIN
    SET NOCOUNT ON;
    SELECT 'class' AS Scope, FeeHeadId, ClassId, CAST(NULL AS INT) AS CategoryId, FeeMonth, Amount FROM dbo.ClassFee
    UNION ALL
    SELECT CASE WHEN ClassId IS NULL THEN 'category' ELSE 'classcat' END, FeeHeadId, ClassId, CategoryId, FeeMonth, Amount FROM dbo.CategoryFee;
END
GO
/* Replaces every rule with @Rules (Amount NULL = no rule), then re-prices unpaid charges of all active students. */
CREATE OR ALTER PROCEDURE dbo.usp_FeeRule_SaveAll @Rules dbo.FeeRuleList READONLY AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF EXISTS (SELECT 1 FROM @Rules WHERE Amount < 0) THROW 50064, 'Amounts cannot be negative.', 1;
    BEGIN TRAN;
    DELETE dbo.ClassFee;
    INSERT dbo.ClassFee (ClassId, FeeHeadId, FeeMonth, Amount)
    SELECT r.ClassId, r.FeeHeadId, r.FeeMonth, r.Amount FROM @Rules r JOIN dbo.Class c ON c.ClassId = r.ClassId JOIN dbo.FeeHead h ON h.FeeHeadId = r.FeeHeadId
    WHERE r.Scope = 'class' AND r.Amount > 0;
    DELETE dbo.CategoryFee;
    INSERT dbo.CategoryFee (FeeHeadId, CategoryId, ClassId, FeeMonth, Amount)
    SELECT r.FeeHeadId, r.CategoryId, CASE WHEN r.Scope = 'classcat' THEN r.ClassId END, r.FeeMonth, r.Amount
    FROM @Rules r JOIN dbo.StudentCategory c ON c.CategoryId = r.CategoryId JOIN dbo.FeeHead h ON h.FeeHeadId = r.FeeHeadId
    WHERE r.Scope IN ('category', 'classcat') AND r.Amount IS NOT NULL AND (r.Scope = 'category' OR r.ClassId IS NOT NULL);
    COMMIT;
    EXEC dbo.usp_Fee_EnsureAll;
END
GO
/* Effective fee structure of one student: every non-adhoc head (periodic: per charge month) with amount and source */
CREATE OR ALTER PROCEDURE dbo.usp_Student_FeeStructure @StudentId VARCHAR(10) AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @classId INT, @catId INT;
    SELECT @classId = ClassId, @catId = CategoryId FROM dbo.Student WHERE StudentId = @StudentId;
    SELECT h.FeeHeadId, h.Code, h.Name, h.FeeType, m.FeeMonth, ISNULL(r.Amount, 0) AS Amount, ISNULL(r.Source, 'Not set') AS Source,
           ISNULL(b.Amount, 0) AS BaseAmount, ISNULL(b.Source, 'Not set') AS BaseSource,
           o.Amount AS Override
    FROM dbo.FeeHead h
    CROSS APPLY (SELECT CAST(NULL AS TINYINT) AS FeeMonth WHERE h.FeeType <> 'Periodic'
                 UNION ALL SELECT FeeMonth FROM dbo.FeeHeadMonth WHERE FeeHeadId = h.FeeHeadId AND h.FeeType = 'Periodic') m
    OUTER APPLY dbo.fn_FeeResolve(h.FeeHeadId, @StudentId, @classId, @catId, m.FeeMonth) r
    OUTER APPLY dbo.fn_FeeResolve(h.FeeHeadId, NULL, @classId, @catId, m.FeeMonth) b
    LEFT JOIN dbo.StudentFeeOverride o ON o.StudentId = @StudentId AND o.FeeHeadId = h.FeeHeadId
    WHERE h.FeeType <> 'Adhoc' AND h.IsActive = 1
    ORDER BY h.SortOrder, h.FeeHeadId, m.FeeMonth;
END
GO
/* Next free Student ID of every class for the current and next session (year + 2-digit class order + serial) */
CREATE OR ALTER PROCEDURE dbo.usp_Student_NextIds AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @y INT = (SELECT CurrentYear FROM dbo.School WHERE SchoolId = 1);
    SELECT c.ClassId, y.Yr AS SessionYear,
           p.Prefix + RIGHT('0' + CAST(ISNULL((SELECT MAX(CAST(RIGHT(s.StudentId, LEN(s.StudentId) - 6) AS INT)) FROM dbo.Student s WHERE s.StudentId LIKE p.Prefix + '%' AND LEN(s.StudentId) > 6), 0) + 1 AS VARCHAR(4)), 2) AS NextId
    FROM dbo.Class c CROSS JOIN (VALUES (@y), (@y + 1)) y(Yr)
    CROSS APPLY (SELECT CAST(y.Yr AS VARCHAR(4)) + RIGHT('0' + CAST(c.SortOrder AS VARCHAR(2)), 2) AS Prefix) p;
    /* next free roll of every class-section and session */
    SELECT c.ClassId, sec.Section, sh.ShiftId, y.Yr AS SessionYear,
           ISNULL((SELECT MAX(s.Roll) FROM dbo.Student s WHERE s.ClassId = c.ClassId AND s.Section = sec.Section AND s.ShiftId = sh.ShiftId AND s.SessionYear = y.Yr AND s.Status = 'Active'), 0) + 1 AS NextRoll
    FROM dbo.Class c CROSS JOIN (SELECT Name AS Section FROM dbo.Section WHERE IsActive = 1) sec CROSS JOIN dbo.Shift sh CROSS JOIN (VALUES (@y), (@y + 1)) y(Yr);
END
GO
/* Light student list for search pickers */
CREATE OR ALTER PROCEDURE dbo.usp_Student_Pick AS
BEGIN
    SET NOCOUNT ON;
    SELECT s.StudentId, s.Name, c.Name AS ClassName, s.Section, s.Roll, s.Phone, s.Status, s.PhotoPath, s.SessionYear, sh.Name AS ShiftName
    FROM dbo.Student s JOIN dbo.Class c ON c.ClassId = s.ClassId LEFT JOIN dbo.Shift sh ON sh.ShiftId = s.ShiftId ORDER BY c.SortOrder, s.Section, s.Roll;
END
GO

/* ---------- adhoc fee batches ---------- */
/* Posts one batch of adhoc charges. Particulars per line wins; otherwise the batch remarks are stored on each charge. */
CREATE OR ALTER PROCEDURE dbo.usp_Adhoc_Post
    @FeeHeadId INT, @FeeMonth TINYINT, @ClassLabel NVARCHAR(60), @Remarks NVARCHAR(150) = NULL,
    @FileName NVARCHAR(150) = NULL, @CreatedBy NVARCHAR(100), @Lines dbo.AdhocLineList READONLY
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF NOT EXISTS (SELECT 1 FROM dbo.FeeHead WHERE FeeHeadId = @FeeHeadId AND FeeType = 'Adhoc' AND IsActive = 1) THROW 50032, 'Choose an active adhoc fee head.', 1;
    IF @FeeMonth NOT BETWEEN 1 AND 12 THROW 50033, 'Choose the charge month.', 1;
    IF NOT EXISTS (SELECT 1 FROM @Lines) THROW 50034, 'There are no valid rows to post.', 1;
    IF EXISTS (SELECT 1 FROM @Lines WHERE Amount <= 0) THROW 50030, 'Amount must be more than zero.', 1;
    IF EXISTS (SELECT 1 FROM @Lines l WHERE NOT EXISTS (SELECT 1 FROM dbo.Student s WHERE s.StudentId = l.StudentId)) THROW 50031, 'Student not found.', 1;
    IF (SELECT Code FROM dbo.FeeHead WHERE FeeHeadId = @FeeHeadId) = 'OTH'
       AND EXISTS (SELECT 1 FROM @Lines WHERE ISNULL(NULLIF(LTRIM(Particulars), ''), NULLIF(LTRIM(@Remarks), '')) IS NULL)
        THROW 50035, 'Particulars are required for the Other head.', 1;
    DECLARE @year INT = (SELECT CurrentYear FROM dbo.School WHERE SchoolId = 1), @id INT, @no VARCHAR(20);
    BEGIN TRAN;
    SELECT @no = 'ADH-' + RIGHT('000' + CAST(ISNULL(MAX(BatchId), 0) + 1 AS VARCHAR(10)), 3) FROM dbo.AdhocBatch WITH (UPDLOCK, HOLDLOCK);
    INSERT dbo.AdhocBatch (BatchNo, FeeHeadId, ClassLabel, FeeYear, FeeMonth, Remarks, FileName, RowCnt, Total, CreatedBy)
    SELECT @no, @FeeHeadId, @ClassLabel, @year, @FeeMonth, NULLIF(LTRIM(@Remarks), ''), ISNULL(NULLIF(@FileName, ''), 'manual entry'), COUNT(*), SUM(Amount), @CreatedBy FROM @Lines;
    SET @id = SCOPE_IDENTITY();
    INSERT dbo.StudentFee (StudentId, FeeHeadId, FeeYear, FeeMonth, Amount, Particulars, BatchId)
    SELECT l.StudentId, @FeeHeadId, s.SessionYear, @FeeMonth, l.Amount, ISNULL(NULLIF(LTRIM(l.Particulars), ''), NULLIF(LTRIM(@Remarks), '')), @id
    FROM @Lines l JOIN dbo.Student s ON s.StudentId = l.StudentId;
    COMMIT;
    SELECT b.BatchNo, b.RowCnt, b.Total FROM dbo.AdhocBatch b WHERE b.BatchId = @id;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Adhoc_Batches AS
BEGIN
    SET NOCOUNT ON;
    SELECT b.BatchId, b.BatchNo, b.CreatedAt, h.Name AS FeeHead, b.ClassLabel, b.FeeYear, b.FeeMonth, b.Remarks, b.FileName, b.RowCnt, b.Total, b.CreatedBy
    FROM dbo.AdhocBatch b JOIN dbo.FeeHead h ON h.FeeHeadId = b.FeeHeadId ORDER BY b.BatchId DESC;
END
GO
/* Adhoc charges of one student, with what is already paid */
CREATE OR ALTER PROCEDURE dbo.usp_Adhoc_ForStudent @StudentId VARCHAR(10) AS
BEGIN
    SET NOCOUNT ON;
    SELECT sf.StudentFeeId, sf.FeeYear, sf.FeeMonth, h.Name AS FeeHead, h.Code, sf.Particulars, sf.Amount, b.BatchNo,
           ISNULL((SELECT SUM(ri.Amount) FROM dbo.ReceiptItem ri JOIN dbo.Receipt r ON r.ReceiptNo = ri.ReceiptNo WHERE ri.StudentFeeId = sf.StudentFeeId AND r.IsVoid = 0), 0) AS Paid
    FROM dbo.StudentFee sf JOIN dbo.FeeHead h ON h.FeeHeadId = sf.FeeHeadId AND h.FeeType = 'Adhoc'
    LEFT JOIN dbo.AdhocBatch b ON b.BatchId = sf.BatchId
    WHERE sf.StudentId = @StudentId ORDER BY sf.FeeYear DESC, sf.FeeMonth DESC, sf.StudentFeeId DESC;
END
GO

/* ---------- special payments ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_SpecialHead_List AS
BEGIN
    SET NOCOUNT ON;
    SELECT h.HeadId, h.Name, h.Description, h.IsActive, h.SortOrder,
           (SELECT COUNT(*) FROM dbo.SpecialPayment p WHERE p.HeadId = h.HeadId AND p.IsVoid = 0) AS Payments,
           ISNULL((SELECT SUM(Amount) FROM dbo.SpecialPayment p WHERE p.HeadId = h.HeadId AND p.IsVoid = 0), 0) AS Total
    FROM dbo.SpecialPayHead h ORDER BY h.SortOrder, h.HeadId;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_SpecialHead_Save @HeadId INT = NULL, @Name NVARCHAR(60), @Description NVARCHAR(200) = NULL, @IsActive BIT = 1 AS
BEGIN
    SET NOCOUNT ON;
    SET @Name = LTRIM(RTRIM(@Name));
    IF ISNULL(@Name, '') = '' THROW 50140, 'Enter the head name.', 1;
    IF EXISTS (SELECT 1 FROM dbo.SpecialPayHead WHERE Name = @Name AND HeadId <> ISNULL(@HeadId, 0)) THROW 50141, 'A head with this name already exists.', 1;
    IF @HeadId IS NULL
    BEGIN
        INSERT dbo.SpecialPayHead (Name, Description, IsActive, SortOrder)
        VALUES (@Name, NULLIF(LTRIM(@Description), ''), @IsActive, (SELECT ISNULL(MAX(SortOrder), 0) + 1 FROM dbo.SpecialPayHead));
        SET @HeadId = SCOPE_IDENTITY();
    END
    ELSE UPDATE dbo.SpecialPayHead SET Name = @Name, Description = NULLIF(LTRIM(@Description), ''), IsActive = @IsActive WHERE HeadId = @HeadId;
    SELECT @HeadId AS HeadId;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_SpecialHead_Delete @HeadId INT AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM dbo.SpecialPayment WHERE HeadId = @HeadId) THROW 50142, 'Payments were made under this head. Turn it off instead of deleting.', 1;
    DELETE dbo.SpecialPayHead WHERE HeadId = @HeadId;
END
GO
/* Pays one head to one or more staff. Each payment gets a voucher (SP-yyyy-nnnn) and an expense in category Staff Allowance. */
CREATE OR ALTER PROCEDURE dbo.usp_Special_Pay
    @HeadId INT, @ForYear INT = NULL, @ForMonth TINYINT = NULL, @PayDate DATE, @Channel NVARCHAR(20), @Reference NVARCHAR(50) = NULL,
    @By NVARCHAR(100), @Rows dbo.SpecialPayList READONLY
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF NOT EXISTS (SELECT 1 FROM dbo.SpecialPayHead WHERE HeadId = @HeadId AND IsActive = 1) THROW 50143, 'Choose an active payment head.', 1;
    IF NOT EXISTS (SELECT 1 FROM @Rows) THROW 50144, 'Add at least one staff member.', 1;
    IF EXISTS (SELECT 1 FROM @Rows WHERE Amount <= 0) THROW 50145, 'Amount must be more than zero.', 1;
    IF EXISTS (SELECT 1 FROM @Rows r WHERE NOT EXISTS (SELECT 1 FROM dbo.Staff s WHERE s.StaffId = r.StaffId)) THROW 50146, 'Staff not found.', 1;
    IF @PayDate IS NULL OR @PayDate > CAST(GETDATE() AS DATE) THROW 50131, 'Choose a valid payment date (not in the future).', 1;
    IF @ForMonth IS NOT NULL AND (@ForMonth NOT BETWEEN 1 AND 12 OR @ForYear IS NULL) THROW 50147, 'Choose a valid month.', 1;
    IF @Channel <> N'Cash' AND ISNULL(LTRIM(@Reference), '') = '' THROW 50148, 'Reference is required for non-cash payments.', 1;
    DECLARE @cat INT = (SELECT CategoryId FROM dbo.ExpenseCategory WHERE Name = N'Staff Allowance');
    IF @cat IS NULL THROW 50149, 'Expense category Staff Allowance is missing.', 1;
    DECLARE @head NVARCHAR(60) = (SELECT Name FROM dbo.SpecialPayHead WHERE HeadId = @HeadId);
    DECLARE @period NVARCHAR(20) = CASE WHEN @ForMonth IS NULL THEN N'' ELSE N' ' + LEFT(DATENAME(MONTH, DATEFROMPARTS(@ForYear, @ForMonth, 1)), 3) + N' ' + CAST(@ForYear AS NVARCHAR(4)) END;
    DECLARE @done TABLE (SpecialPaymentId INT, VoucherNo VARCHAR(20), Amount DECIMAL(12,2));
    DECLARE @y INT = YEAR(@PayDate), @sid VARCHAR(10), @amt DECIMAL(12,2), @rem NVARCHAR(150), @eid VARCHAR(20), @no VARCHAR(20), @n INT;
    BEGIN TRAN;
    DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT StaffId, Amount, NULLIF(LTRIM(Remarks), '') FROM @Rows;
    OPEN cur; FETCH NEXT FROM cur INTO @sid, @amt, @rem;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        SELECT @n = ISNULL(MAX(CAST(SUBSTRING(VoucherNo, 9, 10) AS INT)), 0) + 1 FROM dbo.SpecialPayment WITH (UPDLOCK, HOLDLOCK) WHERE VoucherNo LIKE 'SP-' + CAST(@y AS VARCHAR(4)) + '-%';
        SET @no = 'SP-' + CAST(@y AS VARCHAR(4)) + '-' + RIGHT('000' + CAST(@n AS VARCHAR(10)), CASE WHEN @n > 9999 THEN LEN(@n) ELSE 4 END);
        EXEC dbo.usp_Expense_NextId @y, @eid OUTPUT;
        INSERT dbo.Expense (ExpenseId, ExpenseDate, CategoryId, Amount, Remarks, Channel, Voucher, IsAuto, CreatedBy)
        SELECT @eid, @PayDate, @cat, @amt, @head + @period + N' – ' + st.Name + N' (' + st.Designation + N')' + ISNULL(N' · ' + @rem, N'') + N' [' + @no + N']',
               @Channel, NULLIF(@Reference, ''), 1, @By
        FROM dbo.Staff st WHERE st.StaffId = @sid;
        INSERT dbo.SpecialPayment (VoucherNo, StaffId, HeadId, Amount, ForYear, ForMonth, Remarks, PayDate, Channel, Reference, ExpenseId, PaidBy)
        OUTPUT inserted.SpecialPaymentId, inserted.VoucherNo, inserted.Amount INTO @done
        VALUES (@no, @sid, @HeadId, @amt, CASE WHEN @ForMonth IS NULL THEN NULL ELSE @ForYear END, @ForMonth, @rem, @PayDate, @Channel, NULLIF(@Reference, ''), @eid, @By);
        FETCH NEXT FROM cur INTO @sid, @amt, @rem;
    END
    CLOSE cur; DEALLOCATE cur;
    COMMIT;
    SELECT COUNT(*) AS Paid, ISNULL(SUM(Amount), 0) AS Total, MIN(VoucherNo) AS FirstVoucher, MAX(VoucherNo) AS LastVoucher, MIN(SpecialPaymentId) AS FirstId FROM @done;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Special_List @From DATE = NULL, @To DATE = NULL, @StaffId VARCHAR(10) = NULL, @HeadId INT = NULL AS
BEGIN
    SET NOCOUNT ON;
    SELECT p.SpecialPaymentId, p.VoucherNo, p.StaffId, st.Name, st.Designation, st.Subject, st.Phone, p.HeadId, h.Name AS Head, p.Amount, p.ForYear, p.ForMonth,
           p.Remarks, p.PayDate, p.Channel, p.Reference, p.ExpenseId, p.PaidBy, p.CreatedAt, p.IsVoid, p.VoidReason, p.VoidBy, p.VoidAt
    FROM dbo.SpecialPayment p JOIN dbo.Staff st ON st.StaffId = p.StaffId JOIN dbo.SpecialPayHead h ON h.HeadId = p.HeadId
    WHERE (@From IS NULL OR p.PayDate >= @From) AND (@To IS NULL OR p.PayDate <= @To)
      AND (@StaffId IS NULL OR p.StaffId = @StaffId) AND (@HeadId IS NULL OR p.HeadId = @HeadId)
    ORDER BY p.PayDate DESC, p.SpecialPaymentId DESC;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Special_Get @SpecialPaymentId INT AS
BEGIN
    SET NOCOUNT ON;
    SELECT p.SpecialPaymentId, p.VoucherNo, p.StaffId, st.Name, st.Designation, st.Subject, st.Phone, p.HeadId, h.Name AS Head, p.Amount, p.ForYear, p.ForMonth,
           p.Remarks, p.PayDate, p.Channel, p.Reference, p.ExpenseId, p.PaidBy, p.CreatedAt, p.IsVoid, p.VoidReason, p.VoidBy, p.VoidAt
    FROM dbo.SpecialPayment p JOIN dbo.Staff st ON st.StaffId = p.StaffId JOIN dbo.SpecialPayHead h ON h.HeadId = p.HeadId
    WHERE p.SpecialPaymentId = @SpecialPaymentId;
END
GO
/* Void a special payment paid by mistake; its expense is voided too. */
CREATE OR ALTER PROCEDURE dbo.usp_Special_Void @SpecialPaymentId INT, @Reason NVARCHAR(200), @By NVARCHAR(100) AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF ISNULL(LTRIM(@Reason), '') = '' THROW 50135, 'Give a reason.', 1;
    BEGIN TRAN;
    UPDATE dbo.SpecialPayment SET IsVoid = 1, VoidReason = @Reason, VoidBy = @By, VoidAt = SYSDATETIME() WHERE SpecialPaymentId = @SpecialPaymentId AND IsVoid = 0;
    IF @@ROWCOUNT = 0 BEGIN ROLLBACK; THROW 50136, 'Payment not found or already void.', 1; END
    UPDATE e SET IsVoid = 1, VoidReason = @Reason, VoidBy = @By, VoidAt = SYSDATETIME()
    FROM dbo.Expense e JOIN dbo.SpecialPayment p ON p.ExpenseId = e.ExpenseId WHERE p.SpecialPaymentId = @SpecialPaymentId;
    COMMIT;
END
GO

/* =========================================================================
   Class teachers (Exam Setup → Teacher-wise). One teacher per class-section; a teacher may lead several.
   ========================================================================= */
CREATE OR ALTER PROCEDURE dbo.usp_ClassTeacher_List AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @y INT = (SELECT CurrentYear FROM dbo.School WHERE SchoolId = 1);
    SELECT c.ClassId, c.Name AS ClassName, x.Section, sh.ShiftId, sh.Name AS ShiftName, ct.StaffId, st.Name AS TeacherName,
           (SELECT COUNT(*) FROM dbo.Student s WHERE s.ClassId = c.ClassId AND s.Section = x.Section AND s.ShiftId = sh.ShiftId AND s.Status = 'Active' AND s.SessionYear = @y) AS Students
    FROM dbo.Class c CROSS JOIN (SELECT Name AS Section, SortOrder AS SecSort FROM dbo.Section WHERE IsActive = 1) x CROSS JOIN dbo.Shift sh
    LEFT JOIN dbo.ClassTeacher ct ON ct.ClassId = c.ClassId AND ct.Section = x.Section AND ct.ShiftId = sh.ShiftId
    LEFT JOIN dbo.Staff st ON st.StaffId = ct.StaffId
    WHERE sh.IsActive = 1
    ORDER BY c.SortOrder, sh.SortOrder, x.SecSort, x.Section;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_ClassTeacher_Set @ClassId INT, @Section NVARCHAR(30), @StaffId VARCHAR(10) = NULL, @ShiftId INT = 1 AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM dbo.Section WHERE Name = @Section) THROW 50200, N'Unknown section.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Shift WHERE ShiftId = @ShiftId) THROW 50203, N'Unknown shift.', 1;
    IF NULLIF(@StaffId, '') IS NULL
    BEGIN
        DELETE dbo.ClassTeacher WHERE ClassId = @ClassId AND Section = @Section AND ShiftId = @ShiftId;
        RETURN;
    END
    IF NOT EXISTS (SELECT 1 FROM dbo.Staff WHERE StaffId = @StaffId AND Status = 'Active') THROW 50201, N'Choose an active staff member.', 1;
    UPDATE dbo.ClassTeacher SET StaffId = @StaffId WHERE ClassId = @ClassId AND Section = @Section AND ShiftId = @ShiftId;
    IF @@ROWCOUNT = 0 INSERT dbo.ClassTeacher (ClassId, Section, ShiftId, StaffId) VALUES (@ClassId, @Section, @ShiftId, @StaffId);
END
GO
/* Class-sections a teacher leads (attendance, dashboard). */
CREATE OR ALTER PROCEDURE dbo.usp_Teacher_Classes @StaffId VARCHAR(10) AS
BEGIN
    SET NOCOUNT ON;
    SELECT ct.ClassId, c.Name AS ClassName, ct.Section, ct.ShiftId, sh.Name AS ShiftName
    FROM dbo.ClassTeacher ct JOIN dbo.Class c ON c.ClassId = ct.ClassId JOIN dbo.Shift sh ON sh.ShiftId = ct.ShiftId
    WHERE ct.StaffId = @StaffId ORDER BY sh.SortOrder, c.SortOrder, ct.Section;
END
GO
/* Tag a set of subjects (any class) to one teacher: the listed subjects get the teacher, the teacher's other subjects are untagged. */
CREATE OR ALTER PROCEDURE dbo.usp_Subject_TagTeacher @StaffId VARCHAR(10), @SubjectIds dbo.IdList READONLY AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM dbo.Staff WHERE StaffId = @StaffId) THROW 50202, N'Teacher not found.', 1;
    BEGIN TRAN;
        UPDATE dbo.Subject SET TeacherStaffId = NULL
        WHERE TeacherStaffId = @StaffId AND SubjectId NOT IN (SELECT Id FROM @SubjectIds);
        UPDATE sb SET TeacherStaffId = @StaffId
        FROM dbo.Subject sb JOIN @SubjectIds i ON i.Id = sb.SubjectId WHERE sb.IsActive = 1;
    COMMIT;
END
GO

/* =========================================================================
   Class routine
   ========================================================================= */
CREATE OR ALTER FUNCTION dbo.fn_DayName (@DayNo TINYINT) RETURNS NVARCHAR(10) AS
BEGIN
    RETURN CHOOSE(@DayNo + 1, N'Sunday', N'Monday', N'Tuesday', N'Wednesday', N'Thursday', N'Friday', N'Saturday');
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Period_List @ShiftId INT = NULL AS
BEGIN
    SET NOCOUNT ON;
    SELECT p.PeriodId, p.ShiftId, p.Label, p.StartTime, p.EndTime, p.IsBreak,
           (SELECT COUNT(*) FROM dbo.RoutineSlot s WHERE s.PeriodId = p.PeriodId) AS Used
    FROM dbo.RoutinePeriod p WHERE @ShiftId IS NULL OR p.ShiftId = @ShiftId ORDER BY p.StartTime;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Period_Save @PeriodId INT = NULL, @Label NVARCHAR(30), @StartTime TIME(0), @EndTime TIME(0), @IsBreak BIT = 0, @ShiftId INT = 1 AS
BEGIN
    SET NOCOUNT ON;
    SET @Label = LTRIM(RTRIM(@Label));
    IF ISNULL(@Label, N'') = N'' THROW 50210, N'Enter the period name.', 1;
    IF @EndTime <= @StartTime THROW 50211, N'The end time must be after the start time.', 1;
    IF @PeriodId IS NOT NULL SET @ShiftId = ISNULL((SELECT ShiftId FROM dbo.RoutinePeriod WHERE PeriodId = @PeriodId), @ShiftId);   -- a period stays in its shift
    IF NOT EXISTS (SELECT 1 FROM dbo.Shift WHERE ShiftId = @ShiftId) THROW 50213, N'Unknown shift.', 1;
    DECLARE @clash NVARCHAR(30) = (SELECT TOP 1 Label FROM dbo.RoutinePeriod
                                   WHERE ShiftId = @ShiftId AND PeriodId <> ISNULL(@PeriodId, 0) AND StartTime < @EndTime AND EndTime > @StartTime);
    IF @clash IS NOT NULL
    BEGIN
        DECLARE @m NVARCHAR(200) = N'The time overlaps with ' + @clash + N'.';
        THROW 50212, @m, 1;
    END
    IF @PeriodId IS NULL
        INSERT dbo.RoutinePeriod (ShiftId, Label, StartTime, EndTime, IsBreak) VALUES (@ShiftId, @Label, @StartTime, @EndTime, @IsBreak);
    ELSE
    BEGIN
        UPDATE dbo.RoutinePeriod SET Label = @Label, StartTime = @StartTime, EndTime = @EndTime, IsBreak = @IsBreak WHERE PeriodId = @PeriodId;
        IF @IsBreak = 1 DELETE dbo.RoutineSlot WHERE PeriodId = @PeriodId;     -- a break has no classes
    END
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Period_Delete @PeriodId INT AS
BEGIN
    SET NOCOUNT ON;
    DELETE dbo.RoutinePeriod WHERE PeriodId = @PeriodId;    -- its routine slots cascade
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Routine_Class @ClassId INT, @Section NVARCHAR(30), @ShiftId INT = 1 AS
BEGIN
    SET NOCOUNT ON;
    SELECT r.DayNo, r.PeriodId, r.SubjectId, sb.Name AS Subject, r.TeacherStaffId, st.Name AS TeacherName, r.Room
    FROM dbo.RoutineSlot r JOIN dbo.RoutinePeriod p ON p.PeriodId = r.PeriodId AND p.ShiftId = @ShiftId
    LEFT JOIN dbo.Subject sb ON sb.SubjectId = r.SubjectId
    LEFT JOIN dbo.Staff st ON st.StaffId = r.TeacherStaffId
    WHERE r.ClassId = @ClassId AND r.Section = @Section;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Routine_Teacher @StaffId VARCHAR(10) AS
BEGIN
    SET NOCOUNT ON;
    SELECT r.DayNo, r.PeriodId, p.ShiftId, sh.Name AS ShiftName, p.StartTime, p.EndTime, r.ClassId, c.Name AS ClassName, r.Section, r.SubjectId, sb.Name AS Subject, r.TeacherStaffId, r.Room
    FROM dbo.RoutineSlot r JOIN dbo.Class c ON c.ClassId = r.ClassId
    JOIN dbo.RoutinePeriod p ON p.PeriodId = r.PeriodId JOIN dbo.Shift sh ON sh.ShiftId = p.ShiftId
    LEFT JOIN dbo.Subject sb ON sb.SubjectId = r.SubjectId
    WHERE r.TeacherStaffId = @StaffId;
END
GO
/* Filled periods per class-section (routine overview). */
CREATE OR ALTER PROCEDURE dbo.usp_Routine_Overview @ShiftId INT = 1 AS
BEGIN
    SET NOCOUNT ON;
    SELECT c.ClassId, c.Name AS ClassName, x.Section,
           COUNT(CASE WHEN r.SubjectId IS NOT NULL THEN 1 END) AS Filled,
           COUNT(CASE WHEN r.SubjectId IS NOT NULL AND r.TeacherStaffId IS NULL THEN 1 END) AS NoTeacher
    FROM dbo.Class c CROSS JOIN (SELECT Name AS Section, SortOrder AS SecSort FROM dbo.Section WHERE IsActive = 1) x
    LEFT JOIN (dbo.RoutineSlot r JOIN dbo.RoutinePeriod p ON p.PeriodId = r.PeriodId AND p.ShiftId = @ShiftId)
           ON r.ClassId = c.ClassId AND r.Section = x.Section
    GROUP BY c.ClassId, c.Name, c.SortOrder, x.SecSort, x.Section
    ORDER BY c.SortOrder, x.SecSort, x.Section;
END
GO
/* Replaces the whole week of one class-section. A teacher cannot be in two classes in the same period. */
CREATE OR ALTER PROCEDURE dbo.usp_Routine_Save @ClassId INT, @Section NVARCHAR(30), @Slots dbo.RoutineSlotList READONLY, @ShiftId INT = 1 AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM dbo.Section WHERE Name = @Section) THROW 50220, N'Unknown section.', 1;
    IF EXISTS (SELECT 1 FROM @Slots s JOIN dbo.Subject sb ON sb.SubjectId = s.SubjectId WHERE sb.ClassId <> @ClassId OR sb.IsActive = 0)
        THROW 50221, N'A subject in the routine does not belong to this class.', 1;
    IF EXISTS (SELECT 1 FROM @Slots s LEFT JOIN dbo.RoutinePeriod p ON p.PeriodId = s.PeriodId AND p.ShiftId = @ShiftId WHERE p.PeriodId IS NULL)
        THROW 50222, N'A period was changed meanwhile – please reload the page.', 1;
    IF EXISTS (SELECT 1 FROM @Slots s WHERE CHARINDEX(CAST(s.DayNo AS CHAR(1)), (SELECT SchoolDays FROM dbo.School WHERE SchoolId = 1)) = 0)
        THROW 50224, N'The routine has a day that is not a school day.', 1;
    /* a teacher cannot be in two places at overlapping times, in any shift */
    DECLARE @m NVARCHAR(400);
    SELECT TOP 1 @m = st.Name + N' already has ' + c.Name + N'-' + r.Section + CASE WHEN (SELECT COUNT(*) FROM dbo.Shift WHERE IsActive = 1) > 1 THEN N' (' + sh.Name + N')' ELSE N'' END
                    + N' on ' + dbo.fn_DayName(s.DayNo) + N', ' + rp.Label + N' (' + CONVERT(VARCHAR(5), rp.StartTime, 108) + N'–' + CONVERT(VARCHAR(5), rp.EndTime, 108) + N').'
    FROM @Slots s
    JOIN dbo.RoutinePeriod sp ON sp.PeriodId = s.PeriodId
    JOIN dbo.RoutineSlot r ON r.TeacherStaffId = s.TeacherStaffId AND r.DayNo = s.DayNo
    JOIN dbo.RoutinePeriod rp ON rp.PeriodId = r.PeriodId AND rp.StartTime < sp.EndTime AND rp.EndTime > sp.StartTime
    JOIN dbo.Shift sh ON sh.ShiftId = rp.ShiftId
    JOIN dbo.Staff st ON st.StaffId = s.TeacherStaffId JOIN dbo.Class c ON c.ClassId = r.ClassId
    WHERE NOT (r.ClassId = @ClassId AND r.Section = @Section AND rp.ShiftId = @ShiftId)
    ORDER BY s.DayNo, sp.StartTime;
    IF @m IS NOT NULL THROW 50223, @m, 1;
    BEGIN TRAN;
        DELETE r FROM dbo.RoutineSlot r JOIN dbo.RoutinePeriod p ON p.PeriodId = r.PeriodId AND p.ShiftId = @ShiftId
        WHERE r.ClassId = @ClassId AND r.Section = @Section;
        INSERT dbo.RoutineSlot (ClassId, Section, DayNo, PeriodId, SubjectId, TeacherStaffId, Room)
        SELECT @ClassId, @Section, s.DayNo, s.PeriodId, s.SubjectId, NULLIF(s.TeacherStaffId, ''), NULLIF(LTRIM(RTRIM(s.Room)), N'')
        FROM @Slots s JOIN dbo.RoutinePeriod p ON p.PeriodId = s.PeriodId AND p.IsBreak = 0
        WHERE s.SubjectId IS NOT NULL OR NULLIF(s.TeacherStaffId, '') IS NOT NULL;
    COMMIT;
END
GO

/* =========================================================================
   Notice board
   ========================================================================= */
CREATE OR ALTER VIEW dbo.vw_Notice AS
SELECT n.NoticeId, n.Title, n.Body, n.Category, n.Audience, n.PublishDate, n.ExpiryDate, n.IsPinned, n.AttachmentPath, n.AttachmentName,
       n.CreatedBy, n.CreatedAt, n.UpdatedAt,
       (SELECT STRING_AGG(CAST(nc.ClassId AS VARCHAR(10)), ',') FROM dbo.NoticeClass nc WHERE nc.NoticeId = n.NoticeId) AS ClassCsv,
       (SELECT STRING_AGG(c.Name, ', ') WITHIN GROUP (ORDER BY c.SortOrder) FROM dbo.NoticeClass nc JOIN dbo.Class c ON c.ClassId = nc.ClassId WHERE nc.NoticeId = n.NoticeId) AS ClassNames,
       (SELECT COUNT(*) FROM dbo.NoticeExamRow e WHERE e.NoticeId = n.NoticeId) AS ExamRows,
       CAST(CASE WHEN n.PublishDate <= CAST(GETDATE() AS DATE) AND (n.ExpiryDate IS NULL OR n.ExpiryDate >= CAST(GETDATE() AS DATE)) THEN 1 ELSE 0 END AS BIT) AS IsLive
FROM dbo.Notice n;
GO
/* @Scope: Admin = every notice; Staff = live notices for staff; Student = live notices for students of @ClassId. */
CREATE OR ALTER PROCEDURE dbo.usp_Notice_List @Scope VARCHAR(10) = 'Admin', @ClassId INT = NULL, @Top INT = NULL AS
BEGIN
    SET NOCOUNT ON;
    SELECT TOP (ISNULL(@Top, 100000)) v.*
    FROM dbo.vw_Notice v
    WHERE @Scope = 'Admin'
       OR (v.IsLive = 1 AND @Scope = 'Staff' AND v.Audience IN ('All','Staff'))
       OR (v.IsLive = 1 AND @Scope = 'Student' AND v.Audience IN ('All','Students')
           AND (v.ClassCsv IS NULL OR EXISTS (SELECT 1 FROM dbo.NoticeClass nc WHERE nc.NoticeId = v.NoticeId AND nc.ClassId = @ClassId)))
    ORDER BY CASE WHEN v.IsLive = 1 AND v.IsPinned = 1 THEN 0 ELSE 1 END, v.PublishDate DESC, v.NoticeId DESC;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Notice_Get @NoticeId INT AS
BEGIN
    SET NOCOUNT ON;
    SELECT * FROM dbo.vw_Notice WHERE NoticeId = @NoticeId;
    SELECT RowNo, ExamDate, StartTime, EndTime, Subject FROM dbo.NoticeExamRow WHERE NoticeId = @NoticeId ORDER BY ExamDate, StartTime, RowNo;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Notice_Save
    @NoticeId INT = NULL, @Title NVARCHAR(150), @Body NVARCHAR(MAX) = NULL, @Category NVARCHAR(20), @Audience NVARCHAR(10),
    @PublishDate DATE, @ExpiryDate DATE = NULL, @IsPinned BIT = 0, @AttachmentPath NVARCHAR(200) = NULL, @AttachmentName NVARCHAR(150) = NULL,
    @ClassCsv VARCHAR(400) = NULL, @Rows dbo.NoticeExamList READONLY, @By NVARCHAR(100)
AS
BEGIN
    SET NOCOUNT ON;
    SET @Title = LTRIM(RTRIM(@Title));
    IF ISNULL(@Title, N'') = N'' THROW 50230, N'Enter the notice title.', 1;
    IF @Audience NOT IN ('All','Students','Staff') THROW 50231, N'Choose who will see the notice.', 1;
    IF @ExpiryDate IS NOT NULL AND @ExpiryDate < @PublishDate THROW 50232, N'The show-until date cannot be before the publish date.', 1;
    IF @NoticeId IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.Notice WHERE NoticeId = @NoticeId) THROW 50233, N'Notice not found.', 1;
    BEGIN TRAN;
        IF @NoticeId IS NULL
        BEGIN
            INSERT dbo.Notice (Title, Body, Category, Audience, PublishDate, ExpiryDate, IsPinned, AttachmentPath, AttachmentName, CreatedBy)
            VALUES (@Title, NULLIF(@Body, N''), @Category, @Audience, @PublishDate, @ExpiryDate, @IsPinned, @AttachmentPath, @AttachmentName, @By);
            SET @NoticeId = SCOPE_IDENTITY();
        END
        ELSE
            UPDATE dbo.Notice SET Title = @Title, Body = NULLIF(@Body, N''), Category = @Category, Audience = @Audience, PublishDate = @PublishDate,
                   ExpiryDate = @ExpiryDate, IsPinned = @IsPinned, AttachmentPath = @AttachmentPath, AttachmentName = @AttachmentName, UpdatedAt = SYSDATETIME()
            WHERE NoticeId = @NoticeId;
        DELETE dbo.NoticeClass WHERE NoticeId = @NoticeId;
        IF @Audience <> 'Staff'
            INSERT dbo.NoticeClass (NoticeId, ClassId)
            SELECT DISTINCT @NoticeId, c.ClassId FROM STRING_SPLIT(ISNULL(@ClassCsv, ''), ',') x JOIN dbo.Class c ON CAST(c.ClassId AS VARCHAR(10)) = LTRIM(RTRIM(x.value));
        DELETE dbo.NoticeExamRow WHERE NoticeId = @NoticeId;
        INSERT dbo.NoticeExamRow (NoticeId, RowNo, ExamDate, StartTime, EndTime, Subject)
        SELECT @NoticeId, ROW_NUMBER() OVER (ORDER BY ExamDate, StartTime, RowNo), ExamDate, StartTime, EndTime, LTRIM(RTRIM(Subject))
        FROM @Rows WHERE LTRIM(RTRIM(Subject)) <> N'';
    COMMIT;
    SELECT @NoticeId AS NoticeId;
END
GO
/* Returns the attachment path so the page can remove the file. */
CREATE OR ALTER PROCEDURE dbo.usp_Notice_Delete @NoticeId INT AS
BEGIN
    SET NOCOUNT ON;
    SELECT AttachmentPath FROM dbo.Notice WHERE NoticeId = @NoticeId;
    DELETE dbo.Notice WHERE NoticeId = @NoticeId;
END
GO

/* =========================================================================
   Shifts and school days
   ========================================================================= */
CREATE OR ALTER PROCEDURE dbo.usp_Shift_List AS
BEGIN
    SET NOCOUNT ON;
    SELECT sh.ShiftId, sh.Name, sh.IsActive, sh.SortOrder,
           (SELECT COUNT(*) FROM dbo.Student s WHERE s.ShiftId = sh.ShiftId AND s.Status = 'Active') AS Students,
           (SELECT COUNT(*) FROM dbo.RoutinePeriod p WHERE p.ShiftId = sh.ShiftId) AS Periods,
           (SELECT MIN(StartTime) FROM dbo.RoutinePeriod p WHERE p.ShiftId = sh.ShiftId) AS StartTime,
           (SELECT MAX(EndTime) FROM dbo.RoutinePeriod p WHERE p.ShiftId = sh.ShiftId) AS EndTime
    FROM dbo.Shift sh ORDER BY sh.SortOrder, sh.ShiftId;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Shift_Save @ShiftId INT = NULL, @Name NVARCHAR(20), @IsActive BIT = 1 AS
BEGIN
    SET NOCOUNT ON;
    SET @Name = LTRIM(RTRIM(@Name));
    IF ISNULL(@Name, N'') = N'' THROW 50240, N'Enter the shift name.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Shift WHERE Name = @Name AND ShiftId <> ISNULL(@ShiftId, 0)) THROW 50241, N'A shift with this name already exists.', 1;
    IF @ShiftId IS NOT NULL AND @IsActive = 0
    BEGIN
        IF NOT EXISTS (SELECT 1 FROM dbo.Shift WHERE IsActive = 1 AND ShiftId <> @ShiftId) THROW 50242, N'At least one shift must stay active.', 1;
        IF EXISTS (SELECT 1 FROM dbo.Student WHERE ShiftId = @ShiftId AND Status = 'Active')
            THROW 50243, N'Active students are in this shift. Move them to another shift first.', 1;
    END
    IF @ShiftId IS NULL
        INSERT dbo.Shift (Name, IsActive, SortOrder) VALUES (@Name, @IsActive, ISNULL((SELECT MAX(SortOrder) FROM dbo.Shift), 0) + 1);
    ELSE
        UPDATE dbo.Shift SET Name = @Name, IsActive = @IsActive WHERE ShiftId = @ShiftId;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Shift_Delete @ShiftId INT AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM dbo.Student WHERE ShiftId = @ShiftId) THROW 50244, N'Students belong to this shift; switch it off instead.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Shift WHERE IsActive = 1 AND ShiftId <> @ShiftId) THROW 50242, N'At least one shift must stay active.', 1;
    BEGIN TRAN;
        DELETE dbo.ClassTeacher WHERE ShiftId = @ShiftId;
        DELETE dbo.RoutinePeriod WHERE ShiftId = @ShiftId;      -- slots cascade
        DELETE dbo.Shift WHERE ShiftId = @ShiftId;
    COMMIT;
END
GO
/* School days of the week as a list of day numbers, e.g. '6,0,1,2,3,4' = Saturday to Thursday. */
CREATE OR ALTER PROCEDURE dbo.usp_School_SetDays @SchoolDays VARCHAR(20) AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @clean VARCHAR(20) = (SELECT STRING_AGG(v, ',') WITHIN GROUP (ORDER BY v)
                                  FROM (SELECT DISTINCT LTRIM(RTRIM(value)) AS v FROM STRING_SPLIT(ISNULL(@SchoolDays, ''), ',') WHERE LTRIM(RTRIM(value)) IN ('0','1','2','3','4','5','6')) d);
    IF @clean IS NULL THROW 50245, N'Choose at least one school day.', 1;
    UPDATE dbo.School SET SchoolDays = @clean WHERE SchoolId = 1;
END
GO

/* =========================================================================
   Sections (names set by the admin; shared by every class)
   ========================================================================= */
CREATE OR ALTER PROCEDURE dbo.usp_Section_List AS
BEGIN
    SET NOCOUNT ON;
    SELECT sc.SectionId, sc.Name, sc.SortOrder, sc.IsActive,
           (SELECT COUNT(*) FROM dbo.Student s WHERE s.Section = sc.Name AND s.Status = 'Active') AS Students,
           CAST(CASE WHEN EXISTS (SELECT 1 FROM dbo.Student s WHERE s.Section = sc.Name) OR EXISTS (SELECT 1 FROM dbo.StudentHistory h WHERE h.Section = sc.Name) THEN 1 ELSE 0 END AS BIT) AS Used
    FROM dbo.Section sc ORDER BY sc.SortOrder, sc.SectionId;
END
GO
/* Add or rename a section; a rename is carried to students, history, attendance, class teachers and routines. */
CREATE OR ALTER PROCEDURE dbo.usp_Section_Save @SectionId INT = NULL, @Name NVARCHAR(30), @IsActive BIT = 1 AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    SET @Name = LTRIM(RTRIM(@Name));
    IF ISNULL(@Name, N'') = N'' THROW 50250, N'Enter the section name.', 1;
    IF @Name LIKE N'%,%' THROW 50251, N'A section name cannot contain a comma.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Section WHERE Name = @Name AND SectionId <> ISNULL(@SectionId, 0)) THROW 50252, N'A section with this name already exists.', 1;
    IF @SectionId IS NULL
    BEGIN
        INSERT dbo.Section (Name, SortOrder, IsActive) VALUES (@Name, ISNULL((SELECT MAX(SortOrder) FROM dbo.Section), 0) + 1, @IsActive);
        RETURN;
    END
    DECLARE @old NVARCHAR(30) = (SELECT Name FROM dbo.Section WHERE SectionId = @SectionId);
    IF @old IS NULL THROW 50253, N'Section not found.', 1;
    IF @IsActive = 0
    BEGIN
        IF NOT EXISTS (SELECT 1 FROM dbo.Section WHERE IsActive = 1 AND SectionId <> @SectionId) THROW 50254, N'At least one section must stay active.', 1;
        IF EXISTS (SELECT 1 FROM dbo.Student WHERE Section = @old AND Status = 'Active') THROW 50255, N'Active students are in this section. Move them first.', 1;
    END
    BEGIN TRAN;
        UPDATE dbo.Section SET Name = @Name, IsActive = @IsActive WHERE SectionId = @SectionId;
        IF @old <> @Name COLLATE Latin1_General_BIN
        BEGIN
            UPDATE dbo.Student SET Section = @Name WHERE Section = @old;
            UPDATE dbo.StudentHistory SET Section = @Name WHERE Section = @old;
            UPDATE dbo.StudentAttendance SET Section = @Name WHERE Section = @old;
            UPDATE dbo.ClassTeacher SET Section = @Name WHERE Section = @old;
            UPDATE dbo.RoutineSlot SET Section = @Name WHERE Section = @old;
        END
    COMMIT;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Section_Move @SectionId INT, @Direction INT AS
BEGIN
    SET NOCOUNT ON;
    WITH o AS (SELECT SectionId, ROW_NUMBER() OVER (ORDER BY SortOrder, SectionId) AS n FROM dbo.Section)
    UPDATE sc SET SortOrder = o.n FROM dbo.Section sc JOIN o ON o.SectionId = sc.SectionId;
    DECLARE @n INT = (SELECT SortOrder FROM dbo.Section WHERE SectionId = @SectionId);
    UPDATE dbo.Section SET SortOrder = @n WHERE SortOrder = @n + SIGN(@Direction);
    IF @@ROWCOUNT > 0 UPDATE dbo.Section SET SortOrder = @n + SIGN(@Direction) WHERE SectionId = @SectionId;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Section_Delete @SectionId INT AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @n NVARCHAR(30) = (SELECT Name FROM dbo.Section WHERE SectionId = @SectionId);
    IF EXISTS (SELECT 1 FROM dbo.Student WHERE Section = @n) OR EXISTS (SELECT 1 FROM dbo.StudentHistory WHERE Section = @n)
        THROW 50256, N'Students have used this section; switch it off instead.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Section WHERE IsActive = 1 AND SectionId <> @SectionId) THROW 50254, N'At least one section must stay active.', 1;
    BEGIN TRAN;
        DELETE dbo.ClassTeacher WHERE Section = @n;
        DELETE dbo.RoutineSlot WHERE Section = @n;
        DELETE dbo.Section WHERE SectionId = @SectionId;
    COMMIT;
END
GO

/* =========================================================================
   Admin-managed lists (Settings): waiver reasons, notice categories
   ========================================================================= */
CREATE OR ALTER PROCEDURE dbo.usp_Lookup_List @Kind VARCHAR(20) AS
BEGIN
    SET NOCOUNT ON;
    SELECT l.ItemId, l.Kind, l.Name, l.SortOrder, l.IsSystem,
           CASE l.Kind WHEN 'NoticeCategory' THEN (SELECT COUNT(*) FROM dbo.Notice n WHERE n.Category = l.Name)
                       WHEN 'Designation' THEN (SELECT COUNT(*) FROM dbo.Staff s WHERE s.Designation = l.Name)
                       ELSE (SELECT COUNT(*) FROM dbo.Receipt r WHERE r.IsVoid = 0 AND r.Waiver > 0 AND (r.WaiverReason = l.Name OR r.WaiverReason LIKE l.Name + N' – %')) END AS Used
    FROM dbo.LookupItem l WHERE l.Kind = @Kind ORDER BY l.SortOrder, l.ItemId;
END
GO
/* Add or rename; a renamed notice category is carried to its notices. Past receipts keep the reason they were saved with. */
CREATE OR ALTER PROCEDURE dbo.usp_Lookup_Save @Kind VARCHAR(20), @ItemId INT = NULL, @Name NVARCHAR(60) AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    SET @Name = LTRIM(RTRIM(@Name));
    IF @Kind NOT IN ('WaiverReason', 'NoticeCategory', 'Designation') THROW 50270, N'Unknown list.', 1;
    IF ISNULL(@Name, N'') = N'' THROW 50271, N'Enter a name.', 1;
    IF @Kind = 'NoticeCategory' AND LEN(@Name) > 20 THROW 50272, N'A notice category can be at most 20 characters.', 1;
    IF @Kind = 'WaiverReason' AND LEN(@Name) > 60 THROW 50272, N'A waiver reason can be at most 60 characters.', 1;
    IF @Kind = 'Designation' AND LEN(@Name) > 40 THROW 50272, N'A designation can be at most 40 characters.', 1;
    IF EXISTS (SELECT 1 FROM dbo.LookupItem WHERE Kind = @Kind AND Name = @Name AND ItemId <> ISNULL(@ItemId, 0)) THROW 50273, N'This name is already in the list.', 1;
    IF @ItemId IS NULL
    BEGIN
        /* new items go before the system item "Other" in the waiver list */
        DECLARE @sort INT = ISNULL((SELECT MAX(SortOrder) FROM dbo.LookupItem WHERE Kind = @Kind AND NOT (Kind = 'WaiverReason' AND IsSystem = 1)), 0) + 1;
        INSERT dbo.LookupItem (Kind, Name, SortOrder) VALUES (@Kind, @Name, @sort);
        RETURN;
    END
    DECLARE @old NVARCHAR(60), @sys BIT;
    SELECT @old = Name, @sys = IsSystem FROM dbo.LookupItem WHERE ItemId = @ItemId AND Kind = @Kind;
    IF @old IS NULL THROW 50274, N'Item not found.', 1;
    IF @sys = 1 AND @old <> @Name COLLATE Latin1_General_BIN THROW 50275, N'This item is used by the system and cannot be renamed.', 1;
    BEGIN TRAN;
        UPDATE dbo.LookupItem SET Name = @Name WHERE ItemId = @ItemId;
        IF @Kind = 'NoticeCategory' UPDATE dbo.Notice SET Category = @Name WHERE Category = @old;
        IF @Kind = 'Designation' UPDATE dbo.Staff SET Designation = @Name WHERE Designation = @old;
    COMMIT;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Lookup_Move @ItemId INT, @Direction INT AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @k VARCHAR(20) = (SELECT Kind FROM dbo.LookupItem WHERE ItemId = @ItemId);
    WITH o AS (SELECT ItemId, ROW_NUMBER() OVER (ORDER BY SortOrder, ItemId) AS n FROM dbo.LookupItem WHERE Kind = @k)
    UPDATE l SET SortOrder = o.n FROM dbo.LookupItem l JOIN o ON o.ItemId = l.ItemId;
    DECLARE @n INT = (SELECT SortOrder FROM dbo.LookupItem WHERE ItemId = @ItemId);
    UPDATE dbo.LookupItem SET SortOrder = @n WHERE Kind = @k AND SortOrder = @n + SIGN(@Direction);
    IF @@ROWCOUNT > 0 UPDATE dbo.LookupItem SET SortOrder = @n + SIGN(@Direction) WHERE ItemId = @ItemId;
END
GO
/* Removing a notice category moves its notices to General; past receipts keep their waiver reason text. */
CREATE OR ALTER PROCEDURE dbo.usp_Lookup_Delete @ItemId INT AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @k VARCHAR(20), @n NVARCHAR(60), @sys BIT;
    SELECT @k = Kind, @n = Name, @sys = IsSystem FROM dbo.LookupItem WHERE ItemId = @ItemId;
    IF @k IS NULL RETURN;
    IF @sys = 1 THROW 50276, N'This item is used by the system and cannot be removed.', 1;
    IF (SELECT COUNT(*) FROM dbo.LookupItem WHERE Kind = @k) <= 1 THROW 50277, N'Keep at least one item in the list.', 1;
    IF @k = 'Designation'
    BEGIN
        DECLARE @used INT = (SELECT COUNT(*) FROM dbo.Staff WHERE Designation = @n);
        IF @used > 0
        BEGIN
            DECLARE @msg NVARCHAR(200) = CONCAT(@used, N' staff member', CASE WHEN @used = 1 THEN N' has' ELSE N's have' END, N' this designation – change them first.');
            THROW 50278, @msg, 1;
        END
    END
    BEGIN TRAN;
        IF @k = 'NoticeCategory' UPDATE dbo.Notice SET Category = N'General' WHERE Category = @n;
        DELETE dbo.LookupItem WHERE ItemId = @ItemId;
    COMMIT;
END
GO
/* Student categories can be ordered too (the first one is the default) */
CREATE OR ALTER PROCEDURE dbo.usp_StudentCategory_Move @CategoryId INT, @Direction INT AS
BEGIN
    SET NOCOUNT ON;
    WITH o AS (SELECT CategoryId, ROW_NUMBER() OVER (ORDER BY SortOrder, CategoryId) AS n FROM dbo.StudentCategory)
    UPDATE c SET SortOrder = o.n FROM dbo.StudentCategory c JOIN o ON o.CategoryId = c.CategoryId;
    DECLARE @n INT = (SELECT SortOrder FROM dbo.StudentCategory WHERE CategoryId = @CategoryId);
    UPDATE dbo.StudentCategory SET SortOrder = @n WHERE SortOrder = @n + SIGN(@Direction);
    IF @@ROWCOUNT > 0 UPDATE dbo.StudentCategory SET SortOrder = @n + SIGN(@Direction) WHERE CategoryId = @CategoryId;
END
GO

/* =========================================================================
   Leave management
   ========================================================================= */
/* School days in a range (weekends of the school week and holidays are not leave days) */
CREATE OR ALTER FUNCTION dbo.fn_LeaveDays (@From DATE, @To DATE) RETURNS INT AS
BEGIN
    DECLARE @n INT = 0, @d DATE = @From;
    WHILE @d <= @To BEGIN IF dbo.fn_OffReason(@d) = N'' SET @n += 1; SET @d = DATEADD(DAY, 1, @d); END
    RETURN @n;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_LeaveType_List AS
BEGIN
    SET NOCOUNT ON;
    SELECT t.LeaveTypeId, t.Name, t.DaysPerYear, t.IsPaid, t.IsActive, t.SortOrder,
           (SELECT COUNT(*) FROM dbo.LeaveRequest r WHERE r.LeaveTypeId = t.LeaveTypeId) AS Used
    FROM dbo.LeaveType t ORDER BY t.SortOrder, t.LeaveTypeId;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_LeaveType_Save @LeaveTypeId INT = NULL, @Name NVARCHAR(40), @DaysPerYear INT = 0, @IsPaid BIT = 1, @IsActive BIT = 1 AS
BEGIN
    SET NOCOUNT ON;
    SET @Name = LTRIM(RTRIM(@Name));
    IF ISNULL(@Name, N'') = N'' THROW 50300, N'Enter the leave type name.', 1;
    IF @DaysPerYear < 0 OR @DaysPerYear > 366 THROW 50301, N'Days per year must be between 0 (no limit) and 366.', 1;
    IF EXISTS (SELECT 1 FROM dbo.LeaveType WHERE Name = @Name AND LeaveTypeId <> ISNULL(@LeaveTypeId, 0)) THROW 50302, N'A leave type with this name already exists.', 1;
    IF @LeaveTypeId IS NULL
        INSERT dbo.LeaveType (Name, DaysPerYear, IsPaid, IsActive, SortOrder)
        VALUES (@Name, @DaysPerYear, @IsPaid, @IsActive, ISNULL((SELECT MAX(SortOrder) FROM dbo.LeaveType), 0) + 1);
    ELSE UPDATE dbo.LeaveType SET Name = @Name, DaysPerYear = @DaysPerYear, IsPaid = @IsPaid, IsActive = @IsActive WHERE LeaveTypeId = @LeaveTypeId;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_LeaveType_Delete @LeaveTypeId INT AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM dbo.LeaveRequest WHERE LeaveTypeId = @LeaveTypeId) THROW 50303, N'Leave has been applied under this type; switch it off instead.', 1;
    DELETE dbo.LeaveType WHERE LeaveTypeId = @LeaveTypeId;
END
GO
/* Days, allowance and what is already taken / waiting for one staff member, leave type and range (used before applying) */
CREATE OR ALTER PROCEDURE dbo.usp_Leave_Preview @StaffId VARCHAR(10), @LeaveTypeId INT, @From DATE, @To DATE, @LeaveId INT = NULL AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @y INT = YEAR(@From);
    SELECT CASE WHEN @To >= @From AND DATEDIFF(DAY, @From, @To) <= 366 THEN dbo.fn_LeaveDays(@From, @To) ELSE 0 END AS Days,
           t.DaysPerYear AS Quota,
           ISNULL((SELECT SUM(Days) FROM dbo.LeaveRequest WHERE StaffId = @StaffId AND LeaveTypeId = @LeaveTypeId AND YEAR(FromDate) = @y AND Status = 'Approved' AND LeaveId <> ISNULL(@LeaveId, 0)), 0) AS Used,
           ISNULL((SELECT SUM(Days) FROM dbo.LeaveRequest WHERE StaffId = @StaffId AND LeaveTypeId = @LeaveTypeId AND YEAR(FromDate) = @y AND Status = 'Pending' AND LeaveId <> ISNULL(@LeaveId, 0)), 0) AS Pending,
           (SELECT TOP 1 CONVERT(VARCHAR(11), FromDate, 106) + ' – ' + CONVERT(VARCHAR(11), ToDate, 106) + ' (' + Status + ')' FROM dbo.LeaveRequest
             WHERE StaffId = @StaffId AND Status IN ('Pending','Approved') AND FromDate <= @To AND ToDate >= @From AND LeaveId <> ISNULL(@LeaveId, 0)) AS Overlap
    FROM dbo.LeaveType t WHERE t.LeaveTypeId = @LeaveTypeId;
END
GO
/* Approved leave days are shown as Leave (V) in staff attendance; the rows carry "Leave #id" so a cancel can take them back. */
CREATE OR ALTER PROCEDURE dbo.usp_Leave_MarkAttendance @LeaveId INT, @On BIT AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @tag NVARCHAR(100) = N'Leave #' + CAST(@LeaveId AS NVARCHAR(10));
    IF @On = 0 BEGIN DELETE dbo.StaffAttendance WHERE MarkedBy = @tag; RETURN; END
    DECLARE @s VARCHAR(10), @d DATE, @to DATE;
    SELECT @s = StaffId, @d = FromDate, @to = ToDate FROM dbo.LeaveRequest WHERE LeaveId = @LeaveId;
    WHILE @d <= @to
    BEGIN
        IF dbo.fn_OffReason(@d) = N''
        BEGIN
            UPDATE dbo.StaffAttendance SET Status = 'V', InTime = NULL, IsSelf = 0, MarkedBy = @tag, MarkedAt = SYSDATETIME() WHERE AttDate = @d AND StaffId = @s;
            IF @@ROWCOUNT = 0 INSERT dbo.StaffAttendance (AttDate, StaffId, Status, MarkedBy) VALUES (@d, @s, 'V', @tag);
        END
        SET @d = DATEADD(DAY, 1, @d);
    END
END
GO
/* Apply for leave. @Approve = 1: the office applies and approves at once. Returns the new LeaveId. */
CREATE OR ALTER PROCEDURE dbo.usp_Leave_Apply
    @StaffId VARCHAR(10), @LeaveTypeId INT, @From DATE, @To DATE, @Reason NVARCHAR(500), @By NVARCHAR(100), @IsSelf BIT = 0, @Approve BIT = 0
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    SET @Reason = LTRIM(RTRIM(@Reason));
    IF NOT EXISTS (SELECT 1 FROM dbo.Staff WHERE StaffId = @StaffId AND Status = 'Active') THROW 50310, N'Select an active staff member.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.LeaveType WHERE LeaveTypeId = @LeaveTypeId AND IsActive = 1) THROW 50311, N'Select a leave type.', 1;
    IF @From IS NULL OR @To IS NULL OR @To < @From THROW 50312, N'The end date cannot be before the start date.', 1;
    IF DATEDIFF(DAY, @From, @To) > 366 THROW 50313, N'One application can cover at most one year.', 1;
    IF @IsSelf = 1 AND @From < DATEADD(DAY, -30, CAST(GETDATE() AS DATE)) THROW 50314, N'Leave older than 30 days must be entered by the office.', 1;
    IF ISNULL(@Reason, N'') = N'' THROW 50315, N'Write the reason for the leave.', 1;
    DECLARE @p TABLE (Days INT, Quota INT, Used INT, Pending INT, Overlap NVARCHAR(100));
    INSERT @p EXEC dbo.usp_Leave_Preview @StaffId, @LeaveTypeId, @From, @To;
    DECLARE @days INT, @quota INT, @used INT, @pend INT, @ov NVARCHAR(100), @m NVARCHAR(300);
    SELECT @days = Days, @quota = Quota, @used = Used, @pend = Pending, @ov = Overlap FROM @p;
    IF @days = 0 THROW 50316, N'There is no school day in this range (weekend or holiday).', 1;
    IF @ov IS NOT NULL BEGIN SET @m = N'Another leave already covers these dates: ' + @ov + N'.'; THROW 50317, @m, 1; END
    IF @quota > 0 AND @used + @pend + @days > @quota
    BEGIN
        SET @m = N'Not enough balance: ' + CAST(@quota - @used - @pend AS NVARCHAR(10)) + N' day(s) left of ' + CAST(@quota AS NVARCHAR(10))
               + CASE WHEN @pend > 0 THEN N' (' + CAST(@pend AS NVARCHAR(10)) + N' waiting for approval)' ELSE N'' END + N', this request needs ' + CAST(@days AS NVARCHAR(10)) + N'.';
        THROW 50318, @m, 1;
    END
    BEGIN TRAN;
        INSERT dbo.LeaveRequest (StaffId, LeaveTypeId, FromDate, ToDate, Days, Reason, Status, IsSelf, AppliedBy, ActionBy, ActionAt, ActionNote)
        VALUES (@StaffId, @LeaveTypeId, @From, @To, @days, @Reason, CASE WHEN @Approve = 1 THEN 'Approved' ELSE 'Pending' END, @IsSelf, @By,
                CASE WHEN @Approve = 1 THEN @By END, CASE WHEN @Approve = 1 THEN SYSDATETIME() END, CASE WHEN @Approve = 1 THEN N'Entered and approved by the office' END);
        DECLARE @id INT = SCOPE_IDENTITY();
        IF @Approve = 1 EXEC dbo.usp_Leave_MarkAttendance @id, 1;
    COMMIT;
    SELECT @id AS LeaveId;
END
GO
/* Approve / Reject (pending only) or Cancel (pending or approved). @OwnStaffId: a staff member cancelling their own pending request. */
CREATE OR ALTER PROCEDURE dbo.usp_Leave_Action @LeaveId INT, @Action VARCHAR(10), @Note NVARCHAR(300) = NULL, @By NVARCHAR(100), @OwnStaffId VARCHAR(10) = NULL AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @st VARCHAR(10), @staff VARCHAR(10), @type INT, @from DATE, @to DATE, @m NVARCHAR(300);
    SELECT @st = Status, @staff = StaffId, @type = LeaveTypeId, @from = FromDate, @to = ToDate FROM dbo.LeaveRequest WHERE LeaveId = @LeaveId;
    IF @st IS NULL THROW 50320, N'Leave request not found.', 1;
    SET @Note = NULLIF(LTRIM(RTRIM(@Note)), N'');
    IF @OwnStaffId IS NOT NULL AND (@OwnStaffId <> @staff OR @Action <> 'Cancel' OR @st <> 'Pending') THROW 50321, N'Only your own pending request can be cancelled.', 1;
    IF @Action IN ('Approve', 'Reject') AND @st <> 'Pending' THROW 50322, N'This request was already decided.', 1;
    IF @Action = 'Cancel' AND @st NOT IN ('Pending', 'Approved') THROW 50323, N'This request is already closed.', 1;
    IF @Action = 'Reject' AND @Note IS NULL THROW 50324, N'Write why the leave is rejected.', 1;
    IF @Action NOT IN ('Approve', 'Reject', 'Cancel') THROW 50325, N'Unknown action.', 1;
    IF @Action = 'Approve'
    BEGIN
        DECLARE @p TABLE (Days INT, Quota INT, Used INT, Pending INT, Overlap NVARCHAR(100));
        INSERT @p EXEC dbo.usp_Leave_Preview @staff, @type, @from, @to, @LeaveId;
        DECLARE @days INT, @quota INT, @used INT;
        SELECT @days = Days, @quota = Quota, @used = Used FROM @p;
        IF @days = 0 THROW 50316, N'There is no school day left in this range (a holiday may have been added).', 1;
        IF @quota > 0 AND @used + @days > @quota
        BEGIN
            SET @m = N'Not enough balance: ' + CAST(@quota - @used AS NVARCHAR(10)) + N' day(s) left of ' + CAST(@quota AS NVARCHAR(10)) + N', this request needs ' + CAST(@days AS NVARCHAR(10)) + N'.';
            THROW 50318, @m, 1;
        END
        UPDATE dbo.LeaveRequest SET Days = @days WHERE LeaveId = @LeaveId;    -- holidays added since applying are not counted
    END
    BEGIN TRAN;
        UPDATE dbo.LeaveRequest SET Status = CASE @Action WHEN 'Approve' THEN 'Approved' WHEN 'Reject' THEN 'Rejected' ELSE 'Cancelled' END,
               ActionBy = @By, ActionAt = SYSDATETIME(), ActionNote = @Note WHERE LeaveId = @LeaveId;
        IF @Action = 'Approve' EXEC dbo.usp_Leave_MarkAttendance @LeaveId, 1;
        IF @Action = 'Cancel' AND @st = 'Approved' EXEC dbo.usp_Leave_MarkAttendance @LeaveId, 0;
    COMMIT;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Leave_List @StaffId VARCHAR(10) = NULL, @Status VARCHAR(10) = NULL, @Year INT = NULL AS
BEGIN
    SET NOCOUNT ON;
    SELECT r.LeaveId, r.StaffId, s.Name AS StaffName, s.Designation, r.LeaveTypeId, t.Name AS LeaveType, t.IsPaid, r.FromDate, r.ToDate, r.Days, r.Reason,
           r.Status, r.IsSelf, r.AppliedBy, r.AppliedAt, r.ActionBy, r.ActionAt, r.ActionNote
    FROM dbo.LeaveRequest r JOIN dbo.Staff s ON s.StaffId = r.StaffId JOIN dbo.LeaveType t ON t.LeaveTypeId = r.LeaveTypeId
    WHERE (@StaffId IS NULL OR r.StaffId = @StaffId) AND (@Status IS NULL OR r.Status = @Status)
      AND (@Year IS NULL OR YEAR(r.FromDate) = @Year OR YEAR(r.ToDate) = @Year OR r.Status = 'Pending')   -- waiting requests always show
    ORDER BY CASE r.Status WHEN 'Pending' THEN 0 ELSE 1 END, r.FromDate DESC, r.LeaveId DESC;
END
GO
/* Allowance, taken and waiting days of every active staff member (or one) per active leave type in a year */
CREATE OR ALTER PROCEDURE dbo.usp_Leave_Balance @Year INT, @StaffId VARCHAR(10) = NULL AS
BEGIN
    SET NOCOUNT ON;
    SELECT s.StaffId, s.Name AS StaffName, s.Designation, t.LeaveTypeId, t.Name AS LeaveType, t.DaysPerYear AS Quota, t.IsPaid,
           ISNULL(SUM(CASE WHEN r.Status = 'Approved' THEN r.Days END), 0) AS Used,
           ISNULL(SUM(CASE WHEN r.Status = 'Pending' THEN r.Days END), 0) AS Pending
    FROM dbo.Staff s CROSS JOIN dbo.LeaveType t
    LEFT JOIN dbo.LeaveRequest r ON r.StaffId = s.StaffId AND r.LeaveTypeId = t.LeaveTypeId AND YEAR(r.FromDate) = @Year AND r.Status IN ('Approved', 'Pending')
    WHERE s.Status = 'Active' AND t.IsActive = 1 AND (@StaffId IS NULL OR s.StaffId = @StaffId)
    GROUP BY s.StaffId, s.Name, s.Designation, t.LeaveTypeId, t.Name, t.DaysPerYear, t.IsPaid, t.SortOrder
    ORDER BY s.StaffId, t.SortOrder, t.LeaveTypeId;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Leave_Stats AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @t DATE = CAST(GETDATE() AS DATE);
    SELECT (SELECT COUNT(*) FROM dbo.LeaveRequest WHERE Status = 'Pending') AS Pending,
           (SELECT COUNT(DISTINCT StaffId) FROM dbo.LeaveRequest WHERE Status = 'Approved' AND @t BETWEEN FromDate AND ToDate) AS OnLeaveToday,
           (SELECT ISNULL(SUM(Days), 0) FROM dbo.LeaveRequest WHERE Status = 'Approved' AND YEAR(FromDate) = YEAR(@t)) AS ApprovedDays,
           (SELECT COUNT(*) FROM dbo.LeaveRequest WHERE Status = 'Rejected' AND YEAR(FromDate) = YEAR(@t)) AS Rejected,
           (SELECT COUNT(*) FROM dbo.LeaveRequest WHERE Status = 'Approved' AND FromDate > @t) AS Upcoming;
END
GO
/* Calendar data for a date range: holidays, then pending / approved leave overlapping it (all staff or one) */
CREATE OR ALTER PROCEDURE dbo.usp_Leave_Calendar @From DATE, @To DATE, @StaffId VARCHAR(10) = NULL AS
BEGIN
    SET NOCOUNT ON;
    SELECT HolidayDate, Title, HolidayType FROM dbo.Holiday WHERE HolidayDate BETWEEN @From AND @To ORDER BY HolidayDate;
    SELECT r.LeaveId, r.StaffId, s.Name AS StaffName, s.Designation, r.LeaveTypeId, t.Name AS LeaveType, t.IsPaid, r.FromDate, r.ToDate, r.Days, r.Reason, r.Status, r.IsSelf, r.AppliedBy, r.AppliedAt
    FROM dbo.LeaveRequest r JOIN dbo.Staff s ON s.StaffId = r.StaffId JOIN dbo.LeaveType t ON t.LeaveTypeId = r.LeaveTypeId
    WHERE r.Status IN ('Pending', 'Approved') AND r.FromDate <= @To AND r.ToDate >= @From AND (@StaffId IS NULL OR r.StaffId = @StaffId)
    ORDER BY r.FromDate, s.Name;
END
GO
