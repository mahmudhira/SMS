/* =========================================================================
   Olympious SMS – demo data for salary, expenditure, holidays, payable months
   and attendance. Each part runs only while its table is still empty, so it is
   safe on every start and never touches data entered in the app.
   ========================================================================= */
SET NOCOUNT ON;
GO
DECLARE @y INT = (SELECT CurrentYear FROM dbo.School WHERE SchoolId = 1), @today DATE = CAST(GETDATE() AS DATE);

/* ---------- expense categories ---------- */
IF NOT EXISTS (SELECT 1 FROM dbo.ExpenseCategory)
    INSERT dbo.ExpenseCategory (Name, IsSystem, SortOrder) VALUES
    (N'Salary', 1, 1), (N'Utility Bill', 0, 2), (N'Tea / Snacks', 0, 3), (N'Stationery', 0, 4), (N'Maintenance', 0, 5),
    (N'Transport', 0, 6), (N'Rent', 0, 7), (N'Event', 0, 8), (N'Other', 0, 9);

/* ---------- payable months: every class pays all 12 months by default ---------- */
IF NOT EXISTS (SELECT 1 FROM dbo.ClassPayableMonth)
    INSERT dbo.ClassPayableMonth (ClassId, FeeMonth)
    SELECT c.ClassId, m.Mo FROM dbo.Class c CROSS JOIN (SELECT TOP 12 CAST(ROW_NUMBER() OVER (ORDER BY (SELECT 1)) AS TINYINT) AS Mo FROM sys.objects) m;

/* ---------- holiday calendar ---------- */
IF NOT EXISTS (SELECT 1 FROM dbo.Holiday)
    INSERT dbo.Holiday (HolidayDate, Title, HolidayType, CreatedBy)
    SELECT DATEFROMPARTS(@y, m, d), t, ty, N'Admin User' FROM (VALUES
      (2, 21, N'International Mother Language Day', N'Govt. holiday'), (3, 26, N'Independence Day', N'Govt. holiday'),
      (3, 19, N'Eid-ul-Fitr vacation', N'Religious'), (3, 20, N'Eid-ul-Fitr', N'Religious'), (3, 21, N'Eid-ul-Fitr vacation', N'Religious'), (3, 22, N'Eid-ul-Fitr vacation', N'Religious'),
      (4, 14, N'Pohela Boishakh', N'Govt. holiday'), (5, 1, N'May Day', N'Govt. holiday'),
      (5, 26, N'Eid-ul-Adha vacation', N'Religious'), (5, 27, N'Eid-ul-Adha', N'Religious'), (5, 28, N'Eid-ul-Adha vacation', N'Religious'),
      (8, 15, N'National Mourning Day', N'Govt. holiday'), (10, 20, N'Durga Puja (Bijoya Dashami)', N'Religious'),
      (11, 19, N'Annual sports day', N'Other'), (12, 16, N'Victory Day', N'Govt. holiday'), (12, 25, N'Christmas Day', N'Religious'),
      (12, 27, N'Winter vacation', N'School vacation'), (12, 28, N'Winter vacation', N'School vacation'), (12, 29, N'Winter vacation', N'School vacation'),
      (12, 30, N'Winter vacation', N'School vacation'), (12, 31, N'Winter vacation', N'School vacation')) v(m, d, t, ty);

/* ---------- salary revisions: joining salary, and a 10% increment from 1 July for two of every three staff ---------- */
IF NOT EXISTS (SELECT 1 FROM dbo.StaffSalary)
BEGIN
    ;WITH s AS (SELECT StaffId, Salary, JoinDate, CASE WHEN (CAST(SUBSTRING(StaffId, 5, 3) AS INT) - 1) % 3 <> 2 THEN 1 ELSE 0 END AS Raised FROM dbo.Staff WHERE Salary > 0)
    INSERT dbo.StaffSalary (StaffId, Amount, EffectiveDate, Note, CreatedBy)
    SELECT StaffId, CASE WHEN Raised = 1 THEN ROUND(Salary / 1.1 / 500, 0) * 500 ELSE Salary END, ISNULL(JoinDate, DATEFROMPARTS(@y, 1, 1)), N'Joining salary', N'Admin User' FROM s
    UNION ALL
    SELECT StaffId, Salary, DATEFROMPARTS(@y, 7, 1), N'Annual increment', N'Admin User' FROM s WHERE Raised = 1;
    UPDATE st SET Salary = dbo.fn_SalaryOn(st.StaffId, @today) FROM dbo.Staff st WHERE EXISTS (SELECT 1 FROM dbo.StaffSalary x WHERE x.StaffId = st.StaffId);
END

/* ---------- expenditure and salary payments (Jan – last month) ---------- */
IF NOT EXISTS (SELECT 1 FROM dbo.Expense)
BEGIN
    CREATE TABLE #e (Seq INT IDENTITY, ExpenseDate DATE, Cat NVARCHAR(50), Amount DECIMAL(12,2), Remarks NVARCHAR(250), Channel NVARCHAR(20), Voucher NVARCHAR(50),
                     CreatedBy NVARCHAR(100), IsAuto BIT, StaffId VARCHAR(10), PayMonth INT, Basic DECIMAL(12,2), Bonus DECIMAL(12,2), ExpenseId VARCHAR(20));
    DECLARE @n TABLE (n INT PRIMARY KEY);
    INSERT @n SELECT TOP 31 ROW_NUMBER() OVER (ORDER BY (SELECT 1)) FROM sys.objects;

    /* salaries: paid on the 3rd of the next month; festival bonus (half basic) in April and June */
    INSERT #e (ExpenseDate, Cat, Amount, Remarks, Channel, CreatedBy, IsAuto, StaffId, PayMonth, Basic, Bonus)
    SELECT DATEFROMPARTS(@y, m.n, 1), N'Salary', x.Basic + x.Bonus,
           N'Salary ' + LEFT(DATENAME(MONTH, DATEFROMPARTS(@y, m.n, 1)), 3) + N' ' + CAST(@y AS NVARCHAR(4)) + N' – ' + st.Name + N' (' + st.Designation + N')' + CASE WHEN x.Bonus > 0 THEN N' incl. festival bonus' ELSE N'' END,
           CASE WHEN st.Designation IN (N'Peon', N'Guard') THEN N'Cash' ELSE N'Bank' END, N'Admin User', 1, st.StaffId, m.n, x.Basic, x.Bonus
    FROM dbo.Staff st CROSS JOIN @n m
    CROSS APPLY (SELECT dbo.fn_SalaryOn(st.StaffId, EOMONTH(DATEFROMPARTS(@y, m.n, 1))) AS Basic) b
    CROSS APPLY (SELECT b.Basic AS Basic, CASE WHEN m.n IN (4, 6) THEN ROUND(b.Basic / 2, 0) ELSE 0 END AS Bonus) x
    WHERE m.n <= 12 AND DATEADD(DAY, 2, DATEADD(MONTH, 1, DATEFROMPARTS(@y, m.n, 1))) <= @today AND b.Basic IS NOT NULL
      AND ISNULL(st.JoinDate, '19000101') <= EOMONTH(DATEFROMPARTS(@y, m.n, 1));
    UPDATE #e SET ExpenseDate = DATEADD(DAY, 2, DATEADD(MONTH, 1, ExpenseDate)) WHERE IsAuto = 1;

    /* bills, tea, stationery, repairs and events */
    INSERT #e (ExpenseDate, Cat, Amount, Remarks, Channel, Voucher, CreatedBy, IsAuto)
    SELECT DATEFROMPARTS(@y, m.n, 5), N'Utility Bill', 6500 + ABS(CHECKSUM(HASHBYTES('MD5', CONCAT('elec', m.n)))) % 30 * 100,
           N'Electricity bill – ' + DATENAME(MONTH, DATEFROMPARTS(@y, m.n, 1)), N'Bank', CONCAT('DESCO-', RIGHT('0' + CAST(m.n AS VARCHAR(2)), 2), @y), N'Abdul Karim', 0 FROM @n m WHERE m.n <= 12
    UNION ALL SELECT DATEFROMPARTS(@y, m.n, 5), N'Utility Bill', 1500, N'Internet bill – ' + DATENAME(MONTH, DATEFROMPARTS(@y, m.n, 1)), N'bKash', NULL, N'Abdul Karim', 0 FROM @n m WHERE m.n <= 12
    UNION ALL SELECT DATEFROMPARTS(@y, m.n, 10), N'Utility Bill', 1200 + ABS(CHECKSUM(HASHBYTES('MD5', CONCAT('water', m.n)))) % 8 * 100,
           N'Water bill – ' + DATENAME(MONTH, DATEFROMPARTS(@y, m.n, 1)), N'Cash', NULL, N'Abdul Karim', 0 FROM @n m WHERE m.n <= 11
    UNION ALL SELECT DATEFROMPARTS(@y, m.n, 12), N'Stationery', 800 + ABS(CHECKSUM(HASHBYTES('MD5', CONCAT('stat', m.n)))) % 25 * 100,
           CHOOSE(m.n % 4 + 1, N'Chalk, marker & duster', N'Printer paper & toner', N'Register khata', N'Exam answer sheets'), N'Cash', NULL, N'Abdul Karim', 0 FROM @n m WHERE m.n <= 12 AND m.n % 2 = 1
    UNION ALL SELECT DATEFROMPARTS(@y, m.n, 18), N'Maintenance', 4500 + ABS(CHECKSUM(HASHBYTES('MD5', CONCAT('mnt', m.n)))) % 20 * 250,
           CASE m.n WHEN 3 THEN N'Fan repair – Class 6' ELSE N'Bench repair' END, N'Cash', NULL, N'Selina Parvin', 0 FROM @n m WHERE m.n IN (3, 8)
    UNION ALL SELECT DATEFROMPARTS(@y, 2, 21), N'Event', 12000, N'Ekushey February programme', N'Cash', NULL, N'Selina Parvin', 0
    UNION ALL SELECT DATEFROMPARTS(@y, 3, 26), N'Event', 15000, N'Independence Day sports', N'Cash', NULL, N'Selina Parvin', 0
    UNION ALL SELECT DATEFROMPARTS(@y, 12, 16), N'Event', 8000, N'Victory Day programme', N'Cash', NULL, N'Selina Parvin', 0
    UNION ALL
    SELECT DATEFROMPARTS(@y, m.n, d.n), N'Tea / Snacks', CHOOSE(ABS(CHECKSUM(HASHBYTES('MD5', CONCAT('tea', m.n, '-', d.n)))) % 6 + 1, 50, 60, 80, 120, 150, 200),
           CHOOSE(ABS(CHECKSUM(HASHBYTES('MD5', CONCAT('tr', m.n, '-', d.n)))) % 5 + 1, N'Cha', N'Cha & biscuit – teachers room', N'Tea for guardian meeting', N'Snacks – staff meeting', N'Cha – visitors'),
           N'Cash', NULL, CASE WHEN d.n % 2 = 0 THEN N'Md. Rafiq' ELSE N'Abdul Karim' END, 0
    FROM @n m CROSS JOIN @n d WHERE m.n <= 12 AND d.n <= 26 AND d.n % 4 = 2;

    DELETE #e WHERE ExpenseDate > @today;
    ;WITH o AS (SELECT Seq, ROW_NUMBER() OVER (ORDER BY ExpenseDate, IsAuto DESC, Seq) AS rn, YEAR(ExpenseDate) AS yr FROM #e)
    UPDATE e SET ExpenseId = CONCAT('EXP-', o.yr, '-', RIGHT('000' + CAST(o.rn AS VARCHAR(6)), 4)) FROM #e e JOIN o ON o.Seq = e.Seq;

    INSERT dbo.Expense (ExpenseId, ExpenseDate, CategoryId, Amount, Remarks, Channel, Voucher, IsAuto, CreatedBy, CreatedAt)
    SELECT e.ExpenseId, e.ExpenseDate, c.CategoryId, e.Amount, e.Remarks, e.Channel, e.Voucher, e.IsAuto, e.CreatedBy, DATEADD(HOUR, 11, CAST(e.ExpenseDate AS DATETIME2(0)))
    FROM #e e JOIN dbo.ExpenseCategory c ON c.Name = e.Cat;
    INSERT dbo.SalaryPayment (StaffId, PayYear, PayMonth, Basic, Bonus, Deduction, Note, PayDate, Channel, ExpenseId, PaidBy, CreatedAt)
    SELECT e.StaffId, @y, e.PayMonth, e.Basic, e.Bonus, 0, CASE WHEN e.Bonus > 0 THEN N'Festival bonus' END, e.ExpenseDate, e.Channel, e.ExpenseId, N'Admin User',
           DATEADD(HOUR, 11, CAST(e.ExpenseDate AS DATETIME2(0)))
    FROM #e e WHERE e.IsAuto = 1;
    DROP TABLE #e;
END

/* ---------- attendance from 1 November to yesterday ---------- */
IF NOT EXISTS (SELECT 1 FROM dbo.StudentAttendance)
BEGIN
    DECLARE @from DATE = DATEFROMPARTS(@y, 11, 1), @to DATE = DATEADD(DAY, -1, @today);
    IF @to >= @from
    BEGIN
        INSERT dbo.StudentAttendance (AttDate, StudentId, ClassId, Section, Status, MarkedBy, MarkedAt)
        SELECT d.D, s.StudentId, s.ClassId, s.Section,
               CASE WHEN h.v < 86 THEN 'P' WHEN h.v < 92 THEN 'L' WHEN h.v < 97 THEN 'A' ELSE 'V' END,
               ISNULL(ct.Name, N'Class teacher'), DATEADD(MINUTE, 555, CAST(d.D AS DATETIME2(0)))
        FROM dbo.fn_SchoolDays(@from, @to) d
        JOIN dbo.Student s ON s.Status = 'Active' AND s.SessionYear = @y AND s.AdmissionDate <= d.D
        LEFT JOIN dbo.ClassTeacher cth ON cth.ClassId = s.ClassId AND cth.Section = s.Section AND cth.ShiftId = s.ShiftId LEFT JOIN dbo.Staff ct ON ct.StaffId = cth.StaffId
        CROSS APPLY (SELECT ABS(CHECKSUM(HASHBYTES('MD5', CONCAT(s.StudentId, d.D)))) % 100 AS v) h;
    END
END
IF NOT EXISTS (SELECT 1 FROM dbo.StaffAttendance)
BEGIN
    DECLARE @f2 DATE = DATEFROMPARTS(@y, 11, 1), @t2 DATE = DATEADD(DAY, -1, @today);
    IF @t2 >= @f2
        INSERT dbo.StaffAttendance (AttDate, StaffId, Status, InTime, IsSelf, MarkedBy, MarkedAt)
        SELECT d.D, st.StaffId, x.St,
               CASE x.St WHEN 'P' THEN DATEADD(MINUTE, 450 + h.v % 25, CAST('00:00' AS TIME(0))) WHEN 'L' THEN DATEADD(MINUTE, 485 + h.v % 40, CAST('00:00' AS TIME(0))) END,
               CASE WHEN st.Designation = N'Teacher' AND x.St IN ('P','L') AND h.v % 2 = 0 THEN 1 ELSE 0 END,
               N'Selina Parvin', DATEADD(MINUTE, 600, CAST(d.D AS DATETIME2(0)))
        FROM dbo.fn_SchoolDays(@f2, @t2) d
        JOIN dbo.Staff st ON st.Status = 'Active' AND ISNULL(st.JoinDate, '19000101') <= d.D
        CROSS APPLY (SELECT ABS(CHECKSUM(HASHBYTES('MD5', CONCAT(st.StaffId, d.D)))) % 100 AS v) h
        CROSS APPLY (SELECT CASE WHEN h.v < 86 THEN 'P' WHEN h.v < 92 THEN 'L' WHEN h.v < 97 THEN 'A' ELSE 'V' END AS St) x;
END
GO

/* ---------- student categories, fee component details and category fee rules (template parity) ---------- */
IF NOT EXISTS (SELECT 1 FROM dbo.StudentCategory)
BEGIN
    INSERT dbo.StudentCategory (Name, SortOrder) VALUES (N'General', 1), (N'Sibling', 2), (N'Staff Child', 3), (N'Freedom Fighter', 4), (N'Scholarship', 5);
    DECLARE @gen INT = (SELECT CategoryId FROM dbo.StudentCategory WHERE Name = N'General'),
            @sib INT = (SELECT CategoryId FROM dbo.StudentCategory WHERE Name = N'Sibling'),
            @stf INT = (SELECT CategoryId FROM dbo.StudentCategory WHERE Name = N'Staff Child'),
            @ff  INT = (SELECT CategoryId FROM dbo.StudentCategory WHERE Name = N'Freedom Fighter'),
            @sch INT = (SELECT CategoryId FROM dbo.StudentCategory WHERE Name = N'Scholarship');
    /* every 10th student is a sibling, a few are staff children / freedom fighter quota / scholarship */
    ;WITH n AS (SELECT StudentId, ROW_NUMBER() OVER (ORDER BY StudentId) AS r FROM dbo.Student)
    UPDATE s SET CategoryId = CASE WHEN n.r % 10 = 3 THEN @sib WHEN n.r % 17 = 5 THEN @stf WHEN n.r % 23 = 7 THEN @ff WHEN n.r % 29 = 11 THEN @sch ELSE @gen END
    FROM dbo.Student s JOIN n ON n.StudentId = s.StudentId WHERE s.CategoryId IS NULL;
    UPDATE s SET FatherName = CASE WHEN s.Relation = N'Father' THEN s.Guardian END
    FROM dbo.Student s WHERE s.FatherName IS NULL;
    UPDATE s SET AdmissionSession = ISNULL((SELECT MIN(h.SessionYear) FROM dbo.StudentHistory h WHERE h.StudentId = s.StudentId), s.SessionYear)
    FROM dbo.Student s WHERE s.AdmissionSession IS NULL;

    /* fee components: code, due day, late fine, description */
    UPDATE dbo.FeeHead SET Code = 'TUI', DueDay = 10, LateFine = 50, Description = N'Charged for every payable month.' WHERE Name = N'Tuition Fee' AND Code IS NULL;
    UPDATE dbo.FeeHead SET Code = 'ADM', DueDay = 15, LateFine = 0,  Description = N'Charged once when a student is admitted.' WHERE Name = N'Admission Fee' AND Code IS NULL;
    UPDATE dbo.FeeHead SET Code = 'SES', DueDay = 31, LateFine = 0,  Description = N'Yearly session charge (January).' WHERE Name = N'Session Fee' AND Code IS NULL;
    UPDATE dbo.FeeHead SET Code = 'EXM', DueDay = 20, LateFine = 0,  Description = N'Charged in exam months only.' WHERE Name = N'Exam Fee' AND Code IS NULL;
    UPDATE dbo.FeeHead SET Code = 'LIB', DueDay = 0,  LateFine = 0,  Description = N'Per-student fine uploaded by admin.' WHERE Name = N'Library Fine' AND Code IS NULL;
    UPDATE dbo.FeeHead SET Code = 'OTH', DueDay = 0,  LateFine = 0,  Description = N'Any other one-off charge. The admin writes the particulars (e.g. Lost library book, ID card).' WHERE Name = N'Other' AND Code IS NULL;
    UPDATE dbo.FeeHead SET Code = UPPER(LEFT(REPLACE(Name, ' ', ''), 3)) WHERE Code IS NULL;
    INSERT dbo.FeeHeadMonth (FeeHeadId, FeeMonth)
    SELECT DISTINCT cf.FeeHeadId, cf.FeeMonth FROM dbo.ClassFee cf JOIN dbo.FeeHead h ON h.FeeHeadId = cf.FeeHeadId AND h.FeeType = 'Periodic'
    WHERE cf.FeeMonth IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.FeeHeadMonth x WHERE x.FeeHeadId = cf.FeeHeadId AND x.FeeMonth = cf.FeeMonth);

    /* category rules: staff child / freedom fighter tuition, scholarship free tuition, sibling admission fee */
    DECLARE @tui INT = (SELECT FeeHeadId FROM dbo.FeeHead WHERE Code = 'TUI'), @adm INT = (SELECT FeeHeadId FROM dbo.FeeHead WHERE Code = 'ADM'),
            @exm INT = (SELECT FeeHeadId FROM dbo.FeeHead WHERE Code = 'EXM'), @c10 INT = (SELECT TOP 1 ClassId FROM dbo.Class ORDER BY SortOrder DESC);
    IF @tui IS NOT NULL INSERT dbo.CategoryFee (FeeHeadId, CategoryId, ClassId, FeeMonth, Amount) VALUES (@tui, @stf, NULL, NULL, 500), (@tui, @ff, NULL, NULL, 800), (@tui, @sch, NULL, NULL, 0), (@tui, @stf, @c10, NULL, 1000);
    IF @adm IS NOT NULL INSERT dbo.CategoryFee (FeeHeadId, CategoryId, ClassId, FeeMonth, Amount) VALUES (@adm, @sib, NULL, NULL, 2500);
    IF @exm IS NOT NULL AND EXISTS (SELECT 1 FROM dbo.FeeHeadMonth WHERE FeeHeadId = @exm AND FeeMonth = 11)
        INSERT dbo.CategoryFee (FeeHeadId, CategoryId, ClassId, FeeMonth, Amount) VALUES (@exm, @ff, @c10, 11, 600);
    EXEC dbo.usp_Fee_EnsureAll;
END
GO

/* special payments: expense category + starter heads */
IF NOT EXISTS (SELECT 1 FROM dbo.ExpenseCategory WHERE Name = N'Staff Allowance')
    INSERT dbo.ExpenseCategory (Name, IsSystem, SortOrder) VALUES (N'Staff Allowance', 1, 2);
IF NOT EXISTS (SELECT 1 FROM dbo.SpecialPayHead)
    INSERT dbo.SpecialPayHead (Name, Description, SortOrder) VALUES
        (N'Coaching Allowance', N'Extra coaching / special classes', 1),
        (N'Overtime', N'Work beyond office hours', 2),
        (N'Exam Script Evaluation', N'Checking exam answer scripts (khata dekha)', 3),
        (N'Invigilation Allowance', N'Exam hall duty', 4);
GO

/* class routine: a default school day (8 periods of 40 minutes, tiffin after the 4th) */
IF NOT EXISTS (SELECT 1 FROM dbo.RoutinePeriod)
    INSERT dbo.RoutinePeriod (Label, StartTime, EndTime, IsBreak) VALUES
        (N'1st Period', '08:00', '08:40', 0), (N'2nd Period', '08:40', '09:20', 0), (N'3rd Period', '09:20', '10:00', 0), (N'4th Period', '10:00', '10:40', 0),
        (N'Tiffin', '10:40', '11:10', 1),
        (N'5th Period', '11:10', '11:50', 0), (N'6th Period', '11:50', '12:30', 0), (N'7th Period', '12:30', '13:10', 0);
GO
