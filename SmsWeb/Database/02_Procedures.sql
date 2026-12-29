/* =========================================================================
   Olympious SMS – stored procedures (all data access goes through these)
   Safe to re-run: every object uses CREATE OR ALTER.
   ========================================================================= */
SET NOCOUNT ON;
GO

/* ---------- helpers ---------- */
CREATE OR ALTER FUNCTION dbo.fn_HashPassword (@Salt NVARCHAR(36), @Password NVARCHAR(200))
RETURNS VARBINARY(32) AS
BEGIN
    RETURN HASHBYTES('SHA2_256', CONVERT(VARBINARY(MAX), @Salt + N'|' + @Password));
END
GO

/* Month (1–12) up to which fees are due in the school's current year. */
CREATE OR ALTER FUNCTION dbo.fn_DueMonth ()
RETURNS INT AS
BEGIN
    DECLARE @y INT = (SELECT CurrentYear FROM dbo.School WHERE SchoolId = 1);
    RETURN CASE WHEN YEAR(GETDATE()) > @y THEN 12 WHEN YEAR(GETDATE()) < @y THEN 0 ELSE MONTH(GETDATE()) END;
END
GO

/* All charges of students with paid amount (void receipts excluded) and a due flag. */
CREATE OR ALTER VIEW dbo.vw_StudentFee AS
SELECT sf.StudentFeeId, sf.StudentId, sf.FeeHeadId, fh.Name AS FeeHead, fh.FeeType, sf.FeeYear, sf.FeeMonth, sf.Amount, sf.Particulars,
       ISNULL(p.Paid, 0) AS Paid,
       p.ReceiptNo,
       CAST(CASE WHEN ISNULL(p.Paid, 0) >= sf.Amount THEN 1 ELSE 0 END AS BIT) AS IsPaid,
       CAST(CASE WHEN sf.FeeYear < s.CurrentYear OR (sf.FeeYear = s.CurrentYear AND ISNULL(sf.FeeMonth, 1) <= dbo.fn_DueMonth()) THEN 1 ELSE 0 END AS BIT) AS IsDue
FROM dbo.StudentFee sf
JOIN dbo.FeeHead fh ON fh.FeeHeadId = sf.FeeHeadId
CROSS JOIN (SELECT CurrentYear FROM dbo.School WHERE SchoolId = 1) s
OUTER APPLY (SELECT SUM(ri.Amount) AS Paid, MAX(ri.ReceiptNo) AS ReceiptNo
             FROM dbo.ReceiptItem ri JOIN dbo.Receipt r ON r.ReceiptNo = ri.ReceiptNo AND r.IsVoid = 0
             WHERE ri.StudentFeeId = sf.StudentFeeId) p;
GO

/* Class of each student in every session: the running one (active students) plus past ones kept at promotion. */
CREATE OR ALTER VIEW dbo.vw_StudentYear AS
SELECT StudentId, SessionYear, ClassId, Section, Roll, CAST(0 AS BIT) AS IsPast FROM dbo.Student WHERE Status = 'Active'
UNION ALL
SELECT StudentId, SessionYear, ClassId, Section, Roll, CAST(1 AS BIT) FROM dbo.StudentHistory;
GO

/* ---------- school & lookups ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_School_Get AS
BEGIN
    SET NOCOUNT ON;
    SELECT SchoolId, Name, ShortName, Address, Phone, Email, EIIN, CurrentYear, ReceiptFooter, SchoolDays, LogoPath FROM dbo.School WHERE SchoolId = 1;
END
GO
/* sets (or clears with NULL) the uploaded school logo */
CREATE OR ALTER PROCEDURE dbo.usp_School_SetLogo @LogoPath NVARCHAR(200) = NULL AS
BEGIN
    SET NOCOUNT ON;
    UPDATE dbo.School SET LogoPath = NULLIF(@LogoPath, '') WHERE SchoolId = 1;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_School_Update
    @Name NVARCHAR(150), @ShortName NVARCHAR(20), @Address NVARCHAR(250), @Phone NVARCHAR(50), @Email NVARCHAR(100), @EIIN NVARCHAR(20), @ReceiptFooter NVARCHAR(250)
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE dbo.School SET Name = @Name, ShortName = @ShortName, Address = @Address, Phone = @Phone, Email = @Email, EIIN = @EIIN, ReceiptFooter = @ReceiptFooter WHERE SchoolId = 1;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Class_List AS
BEGIN
    SET NOCOUNT ON;
    SELECT ClassId, Name, SortOrder FROM dbo.Class ORDER BY SortOrder;
END
GO

/* ---------- authentication ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_Auth_UserLogin @Username NVARCHAR(50), @Password NVARCHAR(200)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @id INT;
    SELECT @id = UserId FROM dbo.AppUser
    WHERE Username = @Username AND IsActive = 1 AND PasswordHash = dbo.fn_HashPassword(PasswordSalt, @Password);
    IF @id IS NULL RETURN;
    UPDATE dbo.AppUser SET LastLoginAt = SYSDATETIME() WHERE UserId = @id;
    SELECT u.UserId, u.Username, u.FullName, u.Role, u.StaffId FROM dbo.AppUser u WHERE u.UserId = @id;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Auth_StudentLogin @StudentId VARCHAR(10), @Password NVARCHAR(200)
AS
BEGIN
    SET NOCOUNT ON;
    SELECT s.StudentId, s.Name, c.Name AS ClassName, s.Section
    FROM dbo.Student s JOIN dbo.Class c ON c.ClassId = s.ClassId
    WHERE s.StudentId = @StudentId AND s.Status = 'Active' AND s.PasswordHash = dbo.fn_HashPassword(s.PasswordSalt, @Password);
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Auth_ChangePassword @Kind VARCHAR(10), @Id NVARCHAR(50), @OldPassword NVARCHAR(200), @NewPassword NVARCHAR(200)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @salt NVARCHAR(36) = CONVERT(NVARCHAR(36), NEWID());
    IF @Kind = 'student'
        UPDATE dbo.Student SET PasswordSalt = @salt, PasswordHash = dbo.fn_HashPassword(@salt, @NewPassword)
        WHERE StudentId = @Id AND PasswordHash = dbo.fn_HashPassword(PasswordSalt, @OldPassword);
    ELSE
        UPDATE dbo.AppUser SET PasswordSalt = @salt, PasswordHash = dbo.fn_HashPassword(@salt, @NewPassword)
        WHERE Username = @Id AND PasswordHash = dbo.fn_HashPassword(PasswordSalt, @OldPassword);
    SELECT @@ROWCOUNT AS Changed;
END
GO

/* ---------- users & staff ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_User_List AS
BEGIN
    SET NOCOUNT ON;
    SELECT u.UserId, u.Username, u.FullName, u.Role, u.StaffId, st.Designation, u.IsActive, u.LastLoginAt, u.CreatedAt, u.MenuAccess
    FROM dbo.AppUser u LEFT JOIN dbo.Staff st ON st.StaffId = u.StaffId ORDER BY u.UserId;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_User_Save
    @UserId INT = NULL, @Username NVARCHAR(50), @FullName NVARCHAR(100), @Role NVARCHAR(20), @StaffId VARCHAR(10) = NULL,
    @Password NVARCHAR(200) = NULL, @IsActive BIT = 1, @MenuAccess VARCHAR(1000) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM dbo.AppUser WHERE Username = @Username AND UserId <> ISNULL(@UserId, 0))
        THROW 50001, 'This username is already taken.', 1;
    IF @Role = 'Teacher' AND @StaffId IS NULL THROW 50002, 'A teacher login must be linked to a staff member.', 1;
    DECLARE @salt NVARCHAR(36) = CONVERT(NVARCHAR(36), NEWID());
    IF @UserId IS NULL
    BEGIN
        IF ISNULL(@Password, '') = '' THROW 50003, 'Enter a password for the new user.', 1;
        INSERT dbo.AppUser (Username, FullName, Role, StaffId, PasswordSalt, PasswordHash, IsActive, MenuAccess)
        VALUES (@Username, @FullName, @Role, @StaffId, @salt, dbo.fn_HashPassword(@salt, @Password), @IsActive, NULLIF(@MenuAccess, ''));
        SELECT CAST(SCOPE_IDENTITY() AS INT) AS UserId;
    END
    ELSE
    BEGIN
        UPDATE dbo.AppUser SET Username = @Username, FullName = @FullName, Role = @Role, StaffId = @StaffId, IsActive = @IsActive, MenuAccess = NULLIF(@MenuAccess, '') WHERE UserId = @UserId;
        IF ISNULL(@Password, '') <> ''
            UPDATE dbo.AppUser SET PasswordSalt = @salt, PasswordHash = dbo.fn_HashPassword(@salt, @Password) WHERE UserId = @UserId;
        SELECT @UserId AS UserId;
    END
END
GO
/* menus of a signed-in staff user, read on every request so a change applies at once */
CREATE OR ALTER PROCEDURE dbo.usp_User_Access @Username NVARCHAR(50) AS
BEGIN
    SET NOCOUNT ON;
    SELECT u.Role, u.IsActive, u.MenuAccess, st.PhotoPath
    FROM dbo.AppUser u LEFT JOIN dbo.Staff st ON st.StaffId = u.StaffId WHERE u.Username = @Username;
END
GO
/* Photo of a signed-in student (portal header) */
CREATE OR ALTER PROCEDURE dbo.usp_Student_Photo @StudentId VARCHAR(10) AS
BEGIN
    SET NOCOUNT ON;
    SELECT PhotoPath FROM dbo.Student WHERE StudentId = @StudentId;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Staff_List @Designation NVARCHAR(40) = NULL AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @multi BIT = CASE WHEN (SELECT COUNT(*) FROM dbo.Shift WHERE IsActive = 1) > 1 THEN 1 ELSE 0 END;
    SELECT st.StaffId, st.Name, st.Designation, st.Gender, st.Phone, st.Email, st.Subject, st.JoinDate, st.Salary,
           (SELECT STRING_AGG(c.Name + '-' + ct.Section + CASE WHEN @multi = 1 THEN ' (' + sh.Name + ')' ELSE '' END, ', ')
                   WITHIN GROUP (ORDER BY sh.SortOrder, c.SortOrder, ct.Section)
            FROM dbo.ClassTeacher ct JOIN dbo.Class c ON c.ClassId = ct.ClassId JOIN dbo.Shift sh ON sh.ShiftId = ct.ShiftId WHERE ct.StaffId = st.StaffId) AS ClassTeacherOf, st.Status,
           (SELECT COUNT(*) FROM dbo.Subject sb WHERE sb.TeacherStaffId = st.StaffId AND sb.IsActive = 1) AS SubjectCount,
           st.PhotoPath, st.Remarks,
           (SELECT STRING_AGG(e.Degree, ', ') WITHIN GROUP (ORDER BY e.SortOrder, e.EducationId) FROM dbo.StaffEducation e WHERE e.StaffId = st.StaffId) AS Degrees
    FROM dbo.Staff st
    WHERE @Designation IS NULL OR st.Designation = @Designation
    ORDER BY st.StaffId;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Staff_Save
    @StaffId VARCHAR(10) = NULL, @Name NVARCHAR(100), @Designation NVARCHAR(40), @Gender NVARCHAR(10), @Phone NVARCHAR(30), @Email NVARCHAR(100),
    @Subject NVARCHAR(50), @JoinDate DATE, @Salary DECIMAL(12,2), @ClassTeacherClassId INT = NULL, @ClassTeacherSection CHAR(1) = NULL, @Status NVARCHAR(10) = 'Active',
    @Remarks NVARCHAR(500) = NULL,
    @Education NVARCHAR(MAX) = NULL   -- JSON array [{degree, institute, board, year, result}]; NULL = leave as it is
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF ISNULL(LTRIM(@Name), N'') = N'' THROW 50330, N'Enter the staff name.', 1;
    IF @Education IS NOT NULL AND ISJSON(@Education) = 0 THROW 50331, N'Education details could not be read.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.LookupItem WHERE Kind = 'Designation' AND Name = @Designation)
       AND NOT EXISTS (SELECT 1 FROM dbo.Staff WHERE StaffId = @StaffId AND Designation = @Designation)
        THROW 50332, N'Choose a designation from the list.', 1;
    SET @Remarks = NULLIF(LTRIM(RTRIM(@Remarks)), N'');
    BEGIN TRAN;
    /* class teachers are set in Exam Setup → Teacher-wise (dbo.ClassTeacher); the two old parameters are ignored */
    IF @StaffId IS NULL
    BEGIN
        SELECT @StaffId = 'EMP-' + RIGHT('000' + CAST(ISNULL(MAX(CAST(SUBSTRING(StaffId, 5, 6) AS INT)), 0) + 1 AS VARCHAR(6)), 3) FROM dbo.Staff;
        INSERT dbo.Staff (StaffId, Name, Designation, Gender, Phone, Email, Subject, JoinDate, Salary, Status)
        VALUES (@StaffId, @Name, @Designation, @Gender, @Phone, @Email, @Subject, @JoinDate, @Salary, @Status);
        IF @Salary > 0   -- the joining salary is the first salary revision
            INSERT dbo.StaffSalary (StaffId, Amount, EffectiveDate, Note) VALUES (@StaffId, @Salary, ISNULL(@JoinDate, CAST(GETDATE() AS DATE)), N'Joining salary');
    END
    ELSE
    BEGIN
        /* once a staff member has salary revisions, the salary changes only through a new revision */
        IF NOT EXISTS (SELECT 1 FROM dbo.StaffSalary WHERE StaffId = @StaffId) AND @Salary > 0
            INSERT dbo.StaffSalary (StaffId, Amount, EffectiveDate, Note) VALUES (@StaffId, @Salary, ISNULL(@JoinDate, CAST(GETDATE() AS DATE)), N'Joining salary');
        UPDATE dbo.Staff SET Name = @Name, Designation = @Designation, Gender = @Gender, Phone = @Phone, Email = @Email, Subject = @Subject, JoinDate = @JoinDate,
               Status = @Status,
               Salary = CASE WHEN EXISTS (SELECT 1 FROM dbo.StaffSalary WHERE StaffId = @StaffId) THEN Salary ELSE @Salary END
        WHERE StaffId = @StaffId;
    END
    UPDATE dbo.Staff SET Remarks = @Remarks WHERE StaffId = @StaffId;
    IF @Education IS NOT NULL
    BEGIN
        DELETE dbo.StaffEducation WHERE StaffId = @StaffId;
        INSERT dbo.StaffEducation (StaffId, Degree, Institute, Board, PassYear, Result, SortOrder)
        SELECT @StaffId, LEFT(LTRIM(RTRIM(j.degree)), 80), NULLIF(LEFT(LTRIM(RTRIM(j.institute)), 150), N''), NULLIF(LEFT(LTRIM(RTRIM(j.board)), 100), N''),
               CASE WHEN TRY_CAST(j.yr AS INT) BETWEEN 1950 AND 2100 THEN TRY_CAST(j.yr AS SMALLINT) END, NULLIF(LEFT(LTRIM(RTRIM(j.result)), 30), N''),
               ROW_NUMBER() OVER (ORDER BY (SELECT 1))
        FROM OPENJSON(@Education) WITH (degree NVARCHAR(200) '$.degree', institute NVARCHAR(300) '$.institute', board NVARCHAR(200) '$.board',
                                        yr NVARCHAR(10) '$.year', result NVARCHAR(60) '$.result') j
        WHERE LTRIM(RTRIM(ISNULL(j.degree, N''))) <> N'';
    END
    COMMIT;
    SELECT @StaffId AS StaffId;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Staff_SetPhoto @StaffId VARCHAR(10), @PhotoPath NVARCHAR(200) = NULL AS
BEGIN
    SET NOCOUNT ON;
    UPDATE dbo.Staff SET PhotoPath = @PhotoPath WHERE StaffId = @StaffId;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_StaffEducation_List @StaffId VARCHAR(10) = NULL AS
BEGIN
    SET NOCOUNT ON;
    SELECT EducationId, StaffId, Degree, Institute, Board, PassYear, Result FROM dbo.StaffEducation
    WHERE @StaffId IS NULL OR StaffId = @StaffId ORDER BY StaffId, SortOrder, EducationId;
END
GO

/* Post a student's charges for the session year from the class fee settings (missing ones only). */
/* Amount of one fee head for a student (or a class + category when @StudentId is NULL).
   Priority: Student override > Class + Category > Category > Class default > Component month amount (periodic).
   For a periodic month an exact-month rule wins over an all-month rule.
   No row = not charged. */
CREATE OR ALTER FUNCTION dbo.fn_FeeResolve (@FeeHeadId INT, @StudentId VARCHAR(10), @ClassId INT, @CategoryId INT, @FeeMonth TINYINT)
RETURNS TABLE AS RETURN
SELECT TOP 1 x.Amount, x.Source FROM (
    SELECT o.Amount, CAST('Student' AS VARCHAR(20)) AS Source, 1 AS P, 0 AS M FROM dbo.StudentFeeOverride o WHERE o.StudentId = @StudentId AND o.FeeHeadId = @FeeHeadId
    UNION ALL
    SELECT cf.Amount, 'Class + Category', 2, CASE WHEN cf.FeeMonth IS NULL THEN 1 ELSE 0 END FROM dbo.CategoryFee cf
    WHERE cf.FeeHeadId = @FeeHeadId AND cf.CategoryId = @CategoryId AND cf.ClassId = @ClassId AND (cf.FeeMonth = @FeeMonth OR cf.FeeMonth IS NULL)
    UNION ALL
    SELECT cf.Amount, 'Category', 3, CASE WHEN cf.FeeMonth IS NULL THEN 1 ELSE 0 END FROM dbo.CategoryFee cf
    WHERE cf.FeeHeadId = @FeeHeadId AND cf.CategoryId = @CategoryId AND cf.ClassId IS NULL AND (cf.FeeMonth = @FeeMonth OR cf.FeeMonth IS NULL)
    UNION ALL
    SELECT c.Amount, 'Class Default', 4, CASE WHEN c.FeeMonth IS NULL THEN 1 ELSE 0 END FROM dbo.ClassFee c
    WHERE c.FeeHeadId = @FeeHeadId AND c.ClassId = @ClassId AND (c.FeeMonth = @FeeMonth OR c.FeeMonth IS NULL)
    UNION ALL
    SELECT hm.Amount, 'Component', 5, 0 FROM dbo.FeeHeadMonth hm
    WHERE hm.FeeHeadId = @FeeHeadId AND hm.FeeMonth = @FeeMonth AND hm.Amount > 0
) x ORDER BY x.P, x.M;
GO
CREATE OR ALTER PROCEDURE dbo.usp_Fee_EnsureStudentFees @StudentId VARCHAR(10) AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @classId INT, @catId INT, @year INT, @admYear INT, @admMonth TINYINT, @admSess INT, @active BIT, @custom BIT;
    SELECT @classId = ClassId, @catId = CategoryId, @year = SessionYear, @admYear = YEAR(AdmissionDate), @admMonth = MONTH(AdmissionDate),
           @admSess = ISNULL(AdmissionSession, YEAR(AdmissionDate)), @active = CASE WHEN Status = 'Active' THEN 1 ELSE 0 END, @custom = CustomMonths
    FROM dbo.Student WHERE StudentId = @StudentId;
    IF @classId IS NULL OR @active = 0 RETURN;
    /* months this student pays monthly fees: own list (custom) or the class default (none set = all 12) */
    DECLARE @pm TABLE (Mo TINYINT PRIMARY KEY);
    IF @custom = 1 INSERT @pm SELECT FeeMonth FROM dbo.StudentPayableMonth WHERE StudentId = @StudentId;
    ELSE INSERT @pm SELECT FeeMonth FROM dbo.ClassPayableMonth WHERE ClassId = @classId;
    IF @custom = 0 AND NOT EXISTS (SELECT 1 FROM @pm)
        INSERT @pm SELECT TOP 12 CAST(ROW_NUMBER() OVER (ORDER BY (SELECT 1)) AS TINYINT) FROM sys.objects;
    /* charges start from the admission month in the admission year */
    IF @admYear = @year DELETE @pm WHERE Mo < @admMonth;
    IF @admYear > @year DELETE @pm;
    DECLARE @want TABLE (FeeHeadId INT, FeeType NVARCHAR(10), FeeMonth TINYINT, Amount DECIMAL(12,2));
    INSERT @want SELECT h.FeeHeadId, h.FeeType, m.Mo, r.Amount
    FROM dbo.FeeHead h CROSS JOIN @pm m CROSS APPLY dbo.fn_FeeResolve(h.FeeHeadId, @StudentId, @classId, @catId, NULL) r
    WHERE h.IsActive = 1 AND h.FeeType = 'Monthly' AND r.Amount > 0;
    INSERT @want SELECT h.FeeHeadId, h.FeeType, hm.FeeMonth, r.Amount
    FROM dbo.FeeHead h JOIN dbo.FeeHeadMonth hm ON hm.FeeHeadId = h.FeeHeadId
    CROSS APPLY dbo.fn_FeeResolve(h.FeeHeadId, @StudentId, @classId, @catId, hm.FeeMonth) r
    WHERE h.IsActive = 1 AND h.FeeType = 'Periodic' AND r.Amount > 0 AND @admYear <= @year AND (@admYear < @year OR hm.FeeMonth >= @admMonth);
    /* one-time: once, in the session the student was admitted for */
    INSERT @want SELECT h.FeeHeadId, h.FeeType, CASE WHEN @admYear = @year THEN @admMonth ELSE 1 END, r.Amount
    FROM dbo.FeeHead h CROSS APPLY dbo.fn_FeeResolve(h.FeeHeadId, @StudentId, @classId, @catId, NULL) r
    WHERE h.IsActive = 1 AND h.FeeType = 'OneTime' AND r.Amount > 0 AND @admSess = @year;

    /* unpaid charges follow the current amount (nothing collected against them yet) */
    UPDATE sf SET Amount = w.Amount, FeeMonth = w.FeeMonth
    FROM dbo.StudentFee sf JOIN @want w ON w.FeeHeadId = sf.FeeHeadId AND (w.FeeType = 'OneTime' OR w.FeeMonth = sf.FeeMonth)
    WHERE sf.StudentId = @StudentId AND sf.FeeYear = @year AND (sf.Amount <> w.Amount OR sf.FeeMonth <> w.FeeMonth)
      AND NOT EXISTS (SELECT 1 FROM dbo.ReceiptItem ri JOIN dbo.Receipt r ON r.ReceiptNo = ri.ReceiptNo AND r.IsVoid = 0 WHERE ri.StudentFeeId = sf.StudentFeeId);
    INSERT dbo.StudentFee (StudentId, FeeHeadId, FeeYear, FeeMonth, Amount)
    SELECT @StudentId, w.FeeHeadId, @year, w.FeeMonth, w.Amount FROM @want w
    WHERE NOT EXISTS (SELECT 1 FROM dbo.StudentFee sf WHERE sf.StudentId = @StudentId AND sf.FeeHeadId = w.FeeHeadId AND sf.FeeYear = @year
                      AND (w.FeeType = 'OneTime' OR sf.FeeMonth = w.FeeMonth));
    /* a charge that no longer applies (month not payable, amount removed, head inactive) is dropped unless something was ever collected against it */
    DELETE sf FROM dbo.StudentFee sf JOIN dbo.FeeHead h ON h.FeeHeadId = sf.FeeHeadId AND h.FeeType <> 'Adhoc'
    WHERE sf.StudentId = @StudentId AND sf.FeeYear = @year
      AND NOT EXISTS (SELECT 1 FROM @want w WHERE w.FeeHeadId = sf.FeeHeadId AND (w.FeeType = 'OneTime' OR w.FeeMonth = sf.FeeMonth))
      AND NOT EXISTS (SELECT 1 FROM dbo.ReceiptItem ri WHERE ri.StudentFeeId = sf.StudentFeeId);
END
GO
/* ---------- students ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_Student_List
    @ClassId INT = NULL, @Section NVARCHAR(30) = NULL, @Status NVARCHAR(10) = NULL, @Search NVARCHAR(100) = NULL, @CategoryId INT = NULL, @FeeStatus VARCHAR(5) = NULL,
    @ShiftId INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SELECT * FROM (
        SELECT s.StudentId, s.Name, s.Gender, s.ClassId, c.Name AS ClassName, c.SortOrder, s.Section, s.Roll, s.Guardian, s.Relation, s.Phone, s.SessionYear, s.Status,
               s.InactiveReason, s.CategoryId, ISNULL(cat.Name, N'General') AS Category, s.PhotoPath, s.FatherName, s.MotherName, s.ShiftId, sh.Name AS ShiftName,
               ISNULL(d.Due, 0) AS Due, ISNULL(d.Paid, 0) AS Paid
        FROM dbo.Student s
        JOIN dbo.Class c ON c.ClassId = s.ClassId
        LEFT JOIN dbo.StudentCategory cat ON cat.CategoryId = s.CategoryId
        LEFT JOIN dbo.Shift sh ON sh.ShiftId = s.ShiftId
        OUTER APPLY (SELECT SUM(CASE WHEN v.IsDue = 1 THEN v.Amount - v.Paid ELSE 0 END) AS Due, SUM(v.Paid) AS Paid
                     FROM dbo.vw_StudentFee v WHERE v.StudentId = s.StudentId) d
        WHERE (@ClassId IS NULL OR s.ClassId = @ClassId)
          AND (@Section IS NULL OR s.Section = @Section)
          AND (@Status IS NULL OR s.Status = @Status)
          AND (@CategoryId IS NULL OR s.CategoryId = @CategoryId)
          AND (@ShiftId IS NULL OR s.ShiftId = @ShiftId)
          AND (@Search IS NULL OR s.StudentId LIKE @Search + '%' OR s.Name LIKE '%' + @Search + '%' OR s.Phone LIKE '%' + @Search + '%')
    ) t
    WHERE @FeeStatus IS NULL OR (@FeeStatus = 'Due' AND t.Due > 0) OR (@FeeStatus = 'Clear' AND t.Due <= 0)
    ORDER BY t.SortOrder, t.Section, t.Roll;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Student_Get @StudentId VARCHAR(10) AS
BEGIN
    SET NOCOUNT ON;
    SELECT s.StudentId, s.Name, s.Gender, s.DateOfBirth, s.BloodGroup, s.ClassId, c.Name AS ClassName, s.Section, s.Roll, s.Guardian, s.Relation,
           s.Phone, s.Email, s.Address, s.AdmissionDate, s.SessionYear, s.Status, s.InactiveReason, s.InactiveNote, s.InactiveDate,
           s.FatherName, s.MotherName, s.CategoryId, ISNULL(cat.Name, N'General') AS Category, s.PhotoPath, s.CustomMonths,
           ISNULL(s.AdmissionSession, YEAR(s.AdmissionDate)) AS AdmissionSession, s.ShiftId, sh.Name AS ShiftName,
           ct.Name AS ClassTeacher
    FROM dbo.Student s
    JOIN dbo.Class c ON c.ClassId = s.ClassId
    LEFT JOIN dbo.StudentCategory cat ON cat.CategoryId = s.CategoryId
    LEFT JOIN dbo.Shift sh ON sh.ShiftId = s.ShiftId
    LEFT JOIN dbo.ClassTeacher cth ON cth.ClassId = s.ClassId AND cth.Section = s.Section AND cth.ShiftId = s.ShiftId LEFT JOIN dbo.Staff ct ON ct.StaffId = cth.StaffId
    WHERE s.StudentId = @StudentId;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Student_Save
    @StudentId VARCHAR(10) = NULL, @Name NVARCHAR(100), @Gender NVARCHAR(10), @DateOfBirth DATE = NULL, @BloodGroup NVARCHAR(5) = NULL,
    @ClassId INT, @Section NVARCHAR(30), @Roll INT = NULL, @Guardian NVARCHAR(100) = NULL, @Relation NVARCHAR(20) = NULL, @Phone NVARCHAR(30) = NULL,
    @Email NVARCHAR(100) = NULL, @Address NVARCHAR(250) = NULL, @AdmissionDate DATE = NULL, @SessionYear INT = NULL, @Password NVARCHAR(200) = NULL,
    @FatherName NVARCHAR(100) = NULL, @MotherName NVARCHAR(100) = NULL, @CategoryId INT = NULL, @PhotoPath NVARCHAR(200) = NULL,
    @Status NVARCHAR(10) = NULL, @InactiveReason NVARCHAR(100) = NULL, @InactiveNote NVARCHAR(250) = NULL,
    @SetMonths BIT = 0, @CustomMonths BIT = 0, @Months dbo.MonthList READONLY,
    @SetOverrides BIT = 0, @Overrides dbo.FeeOverrideList READONLY, @ShiftId INT = NULL
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @exists BIT = CASE WHEN EXISTS (SELECT 1 FROM dbo.Student WHERE StudentId = @StudentId) THEN 1 ELSE 0 END;
    /* the session only changes through promotion */
    DECLARE @year INT = CASE WHEN @exists = 1 THEN (SELECT SessionYear FROM dbo.Student WHERE StudentId = @StudentId)
                             ELSE ISNULL(@SessionYear, (SELECT CurrentYear FROM dbo.School WHERE SchoolId = 1)) END;
    IF @CategoryId IS NULL OR NOT EXISTS (SELECT 1 FROM dbo.StudentCategory WHERE CategoryId = @CategoryId)
        SET @CategoryId = (SELECT TOP 1 CategoryId FROM dbo.StudentCategory ORDER BY SortOrder, CategoryId);
    /* no / unknown shift: keep the current one, else the first active shift */
    IF @ShiftId IS NULL OR NOT EXISTS (SELECT 1 FROM dbo.Shift WHERE ShiftId = @ShiftId)
        SET @ShiftId = ISNULL((SELECT ShiftId FROM dbo.Student WHERE StudentId = @StudentId), (SELECT TOP 1 ShiftId FROM dbo.Shift WHERE IsActive = 1 ORDER BY SortOrder, ShiftId));
    SET @Section = LTRIM(RTRIM(@Section));
    IF NOT EXISTS (SELECT 1 FROM dbo.Section WHERE Name = @Section) THROW 50015, N'Unknown section. Add it in Settings > Sections.', 1;
    SET @Status = CASE WHEN @Status = 'Inactive' THEN 'Inactive' WHEN @Status = 'Active' THEN 'Active' END;
    IF @Status = 'Inactive' AND ISNULL(@InactiveReason, '') = '' THROW 50011, 'Choose why the student is inactive.', 1;
    IF @Status = 'Inactive' AND @InactiveReason = N'Other' AND ISNULL(@InactiveNote, '') = '' THROW 50012, 'Write a note for the reason ''Other''.', 1;
    IF @SetMonths = 1 AND @CustomMonths = 1 AND NOT EXISTS (SELECT 1 FROM @Months) THROW 50013, 'Select at least one payable month, or use the class default.', 1;
    IF EXISTS (SELECT 1 FROM @Overrides WHERE Amount < 0) THROW 50014, 'A fee amount cannot be negative.', 1;
    IF @Roll IS NULL
        SELECT @Roll = ISNULL(MAX(Roll), 0) + 1 FROM dbo.Student WHERE ClassId = @ClassId AND Section = @Section AND ShiftId = @ShiftId AND SessionYear = @year AND StudentId <> ISNULL(@StudentId, '');
    IF EXISTS (SELECT 1 FROM dbo.Student WHERE ClassId = @ClassId AND Section = @Section AND ShiftId = @ShiftId AND SessionYear = @year AND Roll = @Roll AND Status = 'Active' AND StudentId <> ISNULL(@StudentId, ''))
        THROW 50010, 'Another active student already has this roll in the class-section and shift.', 1;
    BEGIN TRAN;
    IF @exists = 0
    BEGIN
        /* ID = session year + 2-digit class order + 2-digit serial, e.g. 20260803 (the form or bulk upload may give its own new ID) */
        IF @StudentId IS NULL
        BEGIN
            DECLARE @prefix VARCHAR(6) = CAST(@year AS VARCHAR(4)) + RIGHT('0' + CAST((SELECT SortOrder FROM dbo.Class WHERE ClassId = @ClassId) AS VARCHAR(2)), 2);
            DECLARE @seq INT = ISNULL((SELECT MAX(CAST(RIGHT(StudentId, LEN(StudentId) - 6) AS INT)) FROM dbo.Student WITH (UPDLOCK, HOLDLOCK) WHERE StudentId LIKE @prefix + '%'), 0) + 1;
            SET @StudentId = @prefix + RIGHT('0' + CAST(@seq AS VARCHAR(4)), CASE WHEN @seq > 99 THEN 3 ELSE 2 END);
        END
        DECLARE @salt NVARCHAR(36) = CONVERT(NVARCHAR(36), NEWID());
        INSERT dbo.Student (StudentId, Name, Gender, DateOfBirth, BloodGroup, ClassId, Section, Roll, Guardian, Relation, Phone, Email, Address, AdmissionDate, SessionYear,
                            AdmissionSession, FatherName, MotherName, CategoryId, PhotoPath, Status, InactiveReason, InactiveNote, InactiveDate, PasswordSalt, PasswordHash, ShiftId)
        VALUES (@StudentId, @Name, @Gender, @DateOfBirth, @BloodGroup, @ClassId, @Section, @Roll, @Guardian, @Relation, @Phone, @Email, @Address,
                ISNULL(@AdmissionDate, CAST(GETDATE() AS DATE)), @year, @year, @FatherName, @MotherName, @CategoryId, NULLIF(@PhotoPath, ''),
                ISNULL(@Status, 'Active'), CASE WHEN @Status = 'Inactive' THEN @InactiveReason END, CASE WHEN @Status = 'Inactive' THEN @InactiveNote END,
                CASE WHEN @Status = 'Inactive' THEN CAST(GETDATE() AS DATE) END,
                @salt, dbo.fn_HashPassword(@salt, ISNULL(NULLIF(@Password, N''), N'1')), @ShiftId);
    END
    ELSE
    BEGIN
        UPDATE dbo.Student SET Name = @Name, Gender = @Gender, DateOfBirth = @DateOfBirth, BloodGroup = @BloodGroup, ClassId = @ClassId, Section = @Section, Roll = @Roll,
               Guardian = @Guardian, Relation = @Relation, Phone = @Phone, Email = @Email, Address = @Address, AdmissionDate = ISNULL(@AdmissionDate, AdmissionDate),
               FatherName = @FatherName, MotherName = @MotherName, CategoryId = @CategoryId, ShiftId = @ShiftId,
               PhotoPath = CASE WHEN @PhotoPath IS NULL THEN PhotoPath ELSE NULLIF(@PhotoPath, '') END,
               InactiveDate = CASE WHEN @Status = 'Inactive' AND Status <> 'Inactive' THEN CAST(GETDATE() AS DATE) WHEN @Status = 'Active' THEN NULL ELSE InactiveDate END,
               Status = ISNULL(@Status, Status),
               InactiveReason = CASE WHEN ISNULL(@Status, Status) = 'Inactive' THEN ISNULL(@InactiveReason, InactiveReason) END,
               InactiveNote = CASE WHEN ISNULL(@Status, Status) = 'Inactive' THEN ISNULL(@InactiveNote, InactiveNote) END
        WHERE StudentId = @StudentId;
        IF ISNULL(@Password, N'') <> N''
        BEGIN
            DECLARE @salt2 NVARCHAR(36) = CONVERT(NVARCHAR(36), NEWID());
            UPDATE dbo.Student SET PasswordSalt = @salt2, PasswordHash = dbo.fn_HashPassword(@salt2, @Password) WHERE StudentId = @StudentId;
        END
    END
    IF @SetMonths = 1
    BEGIN
        UPDATE dbo.Student SET CustomMonths = @CustomMonths WHERE StudentId = @StudentId;
        DELETE dbo.StudentPayableMonth WHERE StudentId = @StudentId;
        IF @CustomMonths = 1 INSERT dbo.StudentPayableMonth (StudentId, FeeMonth) SELECT @StudentId, Mo FROM @Months WHERE Mo BETWEEN 1 AND 12;
    END
    IF @SetOverrides = 1
    BEGIN
        DELETE dbo.StudentFeeOverride WHERE StudentId = @StudentId;
        INSERT dbo.StudentFeeOverride (StudentId, FeeHeadId, Amount)
        SELECT @StudentId, o.FeeHeadId, o.Amount FROM @Overrides o JOIN dbo.FeeHead h ON h.FeeHeadId = o.FeeHeadId AND h.FeeType <> 'Adhoc';
    END
    EXEC dbo.usp_Fee_EnsureStudentFees @StudentId;
    COMMIT;
    SELECT @StudentId AS StudentId;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Student_SetStatus @StudentId VARCHAR(10), @Status NVARCHAR(10), @Reason NVARCHAR(100) = NULL, @Note NVARCHAR(250) = NULL AS
BEGIN
    SET NOCOUNT ON;
    UPDATE dbo.Student SET Status = @Status,
           InactiveReason = CASE WHEN @Status = 'Inactive' THEN @Reason END,
           InactiveNote = CASE WHEN @Status = 'Inactive' THEN @Note END,
           InactiveDate = CASE WHEN @Status = 'Inactive' THEN CAST(GETDATE() AS DATE) END
    WHERE StudentId = @StudentId;
    IF @Status = 'Active' EXEC dbo.usp_Fee_EnsureStudentFees @StudentId;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Student_ResetPassword @StudentId VARCHAR(10) AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @salt NVARCHAR(36) = CONVERT(NVARCHAR(36), NEWID());
    UPDATE dbo.Student SET PasswordSalt = @salt, PasswordHash = dbo.fn_HashPassword(@salt, N'1') WHERE StudentId = @StudentId;
END
GO

/* ---------- fee setup ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_FeeHead_List AS
BEGIN
    SET NOCOUNT ON;
    SELECT h.FeeHeadId, h.Code, h.Name, h.FeeType, h.IsActive, h.SortOrder, h.Description, h.DueDay, h.LateFine,
           (SELECT COUNT(DISTINCT ClassId) FROM dbo.ClassFee cf WHERE cf.FeeHeadId = h.FeeHeadId) AS ClassCount,
           STUFF((SELECT ',' + CAST(m.FeeMonth AS VARCHAR(2)) FROM dbo.FeeHeadMonth m WHERE m.FeeHeadId = h.FeeHeadId ORDER BY m.FeeMonth FOR XML PATH('')), 1, 1, '') AS MonthCsv,
           STUFF((SELECT ',' + CAST(m.FeeMonth AS VARCHAR(2)) + ':' + ISNULL(CAST(CAST(m.Amount AS DECIMAL(12,0)) AS VARCHAR(14)), '') FROM dbo.FeeHeadMonth m WHERE m.FeeHeadId = h.FeeHeadId ORDER BY m.FeeMonth FOR XML PATH('')), 1, 1, '') AS MonthAmountCsv,
           CAST(CASE WHEN EXISTS (SELECT 1 FROM dbo.StudentFee sf WHERE sf.FeeHeadId = h.FeeHeadId) THEN 1 ELSE 0 END AS BIT) AS InUse
    FROM dbo.FeeHead h ORDER BY h.SortOrder, h.FeeHeadId;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_FeeHead_Save
    @FeeHeadId INT = NULL, @Name NVARCHAR(60), @FeeType NVARCHAR(10), @IsActive BIT = 1,
    @Code VARCHAR(5) = NULL, @Description NVARCHAR(250) = NULL, @DueDay TINYINT = 10, @LateFine DECIMAL(12,2) = 0, @Months dbo.MonthList READONLY,
    @MonthAmounts dbo.MonthAmountList READONLY   -- periodic: amount of each charge month (NULL = set per class in Fee Configuration)
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    SET @Code = UPPER(LTRIM(RTRIM(@Code)));
    IF ISNULL(@Code, '') = '' THROW 50021, 'Enter a short code for the component.', 1;
    IF EXISTS (SELECT 1 FROM dbo.FeeHead WHERE Name = @Name AND FeeHeadId <> ISNULL(@FeeHeadId, 0)) THROW 50020, 'A fee head with this name already exists.', 1;
    IF EXISTS (SELECT 1 FROM dbo.FeeHead WHERE Code = @Code AND FeeHeadId <> ISNULL(@FeeHeadId, 0)) THROW 50022, 'Another component already uses this code.', 1;
    IF @FeeType = 'Periodic' AND NOT EXISTS (SELECT 1 FROM @Months) AND NOT EXISTS (SELECT 1 FROM @MonthAmounts) THROW 50023, 'Select at least one month.', 1;
    IF EXISTS (SELECT 1 FROM @MonthAmounts WHERE Amount < 0) THROW 50025, 'Month amounts cannot be negative.', 1;
    IF @FeeHeadId IS NOT NULL AND EXISTS (SELECT 1 FROM dbo.FeeHead WHERE FeeHeadId = @FeeHeadId AND FeeType <> @FeeType)
       AND EXISTS (SELECT 1 FROM dbo.StudentFee sf JOIN dbo.ReceiptItem ri ON ri.StudentFeeId = sf.StudentFeeId WHERE sf.FeeHeadId = @FeeHeadId)
        THROW 50024, 'Fees of this component were already collected, so its type cannot change.', 1;
    IF @DueDay > 31 SET @DueDay = 31;
    BEGIN TRAN;
    IF @FeeHeadId IS NULL
    BEGIN
        INSERT dbo.FeeHead (Name, FeeType, IsActive, SortOrder, Code, Description, DueDay, LateFine)
        VALUES (@Name, @FeeType, @IsActive, (SELECT ISNULL(MAX(SortOrder), 0) + 1 FROM dbo.FeeHead), @Code, @Description, ISNULL(@DueDay, 0), ISNULL(@LateFine, 0));
        SET @FeeHeadId = SCOPE_IDENTITY();
    END
    ELSE UPDATE dbo.FeeHead SET Name = @Name, FeeType = @FeeType, IsActive = @IsActive, Code = @Code, Description = @Description,
                               DueDay = ISNULL(@DueDay, 0), LateFine = ISNULL(@LateFine, 0) WHERE FeeHeadId = @FeeHeadId;
    DELETE dbo.FeeHeadMonth WHERE FeeHeadId = @FeeHeadId;
    IF @FeeType = 'Periodic'
        INSERT dbo.FeeHeadMonth (FeeHeadId, FeeMonth, Amount)
        SELECT @FeeHeadId, m.Mo, NULLIF(a.Amount, 0) FROM (SELECT Mo FROM @Months UNION SELECT Mo FROM @MonthAmounts) m
        LEFT JOIN @MonthAmounts a ON a.Mo = m.Mo WHERE m.Mo BETWEEN 1 AND 12;
    /* month-wise amounts only make sense for periodic heads; all-month amounts of a periodic head become month-wise */
    IF @FeeType <> 'Periodic'
    BEGIN
        DELETE dbo.ClassFee WHERE FeeHeadId = @FeeHeadId AND FeeMonth IS NOT NULL;
        DELETE dbo.CategoryFee WHERE FeeHeadId = @FeeHeadId AND FeeMonth IS NOT NULL;
    END
    COMMIT;
    EXEC dbo.usp_Fee_EnsureAll;
    SELECT @FeeHeadId AS FeeHeadId;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_ClassFee_List @FeeHeadId INT = NULL AS
BEGIN
    SET NOCOUNT ON;
    SELECT cf.ClassId, cf.FeeHeadId, cf.FeeMonth, cf.Amount FROM dbo.ClassFee cf WHERE @FeeHeadId IS NULL OR cf.FeeHeadId = @FeeHeadId;
END
GO
/* Amount 0 removes the setting. Unpaid charges of the current year are updated to the new amount. */
CREATE OR ALTER PROCEDURE dbo.usp_ClassFee_Save @ClassId INT, @FeeHeadId INT, @FeeMonth TINYINT = NULL, @Amount DECIMAL(12,2) AS
BEGIN
    SET NOCOUNT ON;
    DELETE dbo.ClassFee WHERE ClassId = @ClassId AND FeeHeadId = @FeeHeadId AND ((@FeeMonth IS NULL AND FeeMonth IS NULL) OR FeeMonth = @FeeMonth);
    IF @Amount > 0 INSERT dbo.ClassFee (ClassId, FeeHeadId, FeeMonth, Amount) VALUES (@ClassId, @FeeHeadId, @FeeMonth, @Amount);
    DECLARE @id VARCHAR(10);
    DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT StudentId FROM dbo.Student WHERE Status = 'Active' AND ClassId = @ClassId;
    OPEN cur; FETCH NEXT FROM cur INTO @id;
    WHILE @@FETCH_STATUS = 0 BEGIN EXEC dbo.usp_Fee_EnsureStudentFees @id; FETCH NEXT FROM cur INTO @id; END
    CLOSE cur; DEALLOCATE cur;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Fee_EnsureAll AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @id VARCHAR(10);
    DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT StudentId FROM dbo.Student WHERE Status = 'Active';
    OPEN cur; FETCH NEXT FROM cur INTO @id;
    WHILE @@FETCH_STATUS = 0 BEGIN EXEC dbo.usp_Fee_EnsureStudentFees @id; FETCH NEXT FROM cur INTO @id; END
    CLOSE cur; DEALLOCATE cur;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Fee_AddAdhoc @StudentId VARCHAR(10), @FeeHeadId INT, @Amount DECIMAL(12,2), @FeeMonth TINYINT = NULL, @Particulars NVARCHAR(150) = NULL AS
BEGIN
    SET NOCOUNT ON;
    IF @Amount <= 0 THROW 50030, 'Amount must be more than zero.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.Student WHERE StudentId = @StudentId) THROW 50031, 'Student not found.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.FeeHead WHERE FeeHeadId = @FeeHeadId AND FeeType = 'Adhoc' AND IsActive = 1) THROW 50032, 'Choose an active adhoc fee head.', 1;
    INSERT dbo.StudentFee (StudentId, FeeHeadId, FeeYear, FeeMonth, Amount, Particulars)
    VALUES (@StudentId, @FeeHeadId, (SELECT SessionYear FROM dbo.Student WHERE StudentId = @StudentId), ISNULL(@FeeMonth, dbo.fn_DueMonth()), @Amount, @Particulars);
END
GO

/* ---------- collection & receipts ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_Student_Ledger @StudentId VARCHAR(10) AS
BEGIN
    SET NOCOUNT ON;
    EXEC dbo.usp_Fee_EnsureStudentFees @StudentId;
    SELECT SUM(CASE WHEN IsDue = 1 THEN Amount ELSE 0 END) AS Payable,
           SUM(Paid) AS Paid,
           SUM(CASE WHEN IsDue = 1 THEN Amount - Paid ELSE 0 END) AS Due,
           SUM(CASE WHEN IsDue = 0 THEN Amount - Paid ELSE 0 END) AS Advance
    FROM dbo.vw_StudentFee WHERE StudentId = @StudentId;
    SELECT v.StudentFeeId, v.FeeHeadId, v.FeeHead, v.FeeType, v.FeeYear, v.FeeMonth, v.Amount, v.Paid, v.IsPaid, v.IsDue, v.ReceiptNo, v.Particulars
    FROM dbo.vw_StudentFee v WHERE v.StudentId = @StudentId
    ORDER BY v.FeeYear, ISNULL(v.FeeMonth, 0), v.FeeHeadId;
END
GO
/* Cash counter (template collection.html).
   @Received NULL = collect the full net amount. Less than net = partial payment: the waiver is taken off the latest selected fees,
   then the cash (after the fine) settles the oldest fees first; the rest stays due. Each receipt line stores what it settled (cash + waiver). */
CREATE OR ALTER PROCEDURE dbo.usp_Collection_Save
    @StudentId VARCHAR(10), @FeeIds dbo.IdList READONLY, @Waiver DECIMAL(12,2) = 0, @WaiverReason NVARCHAR(250) = NULL, @Fine DECIMAL(12,2) = 0,
    @Channel NVARCHAR(20), @Reference NVARCHAR(60) = NULL, @Remarks NVARCHAR(200) = NULL, @CreatedBy NVARCHAR(100), @Received DECIMAL(12,2) = NULL
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    BEGIN TRAN;
    DECLARE @items TABLE (StudentFeeId INT PRIMARY KEY, Ord INT, Bal DECIMAL(12,2), W DECIMAL(12,2) NULL, C DECIMAL(12,2) NULL);
    INSERT @items (StudentFeeId, Ord, Bal)
    SELECT v.StudentFeeId, ROW_NUMBER() OVER (ORDER BY v.FeeYear, ISNULL(v.FeeMonth, 0), h.SortOrder, v.StudentFeeId), v.Amount - v.Paid
    FROM dbo.vw_StudentFee v JOIN @FeeIds f ON f.Id = v.StudentFeeId JOIN dbo.FeeHead h ON h.FeeHeadId = v.FeeHeadId
    WHERE v.StudentId = @StudentId AND v.IsPaid = 0;
    IF NOT EXISTS (SELECT 1 FROM @items) THROW 50040, 'Select at least one unpaid fee.', 1;
    IF (SELECT COUNT(*) FROM @items) <> (SELECT COUNT(*) FROM @FeeIds) THROW 50041, 'Some selected fees are already paid. Reload the page.', 1;
    SET @Waiver = FLOOR(ISNULL(@Waiver, 0)); SET @Fine = ROUND(ISNULL(@Fine, 0), 0);
    DECLARE @sub DECIMAL(12,2) = (SELECT SUM(Bal) FROM @items);
    IF @Waiver < 0 OR @Waiver > @sub THROW 50042, 'Waiver cannot be more than the selected dues.', 1;
    IF @Waiver > 0 AND ISNULL(@WaiverReason, '') = '' THROW 50043, 'Select a waiver reason.', 1;
    IF @Fine < 0 THROW 50044, 'Fine cannot be negative.', 1;
    DECLARE @net DECIMAL(12,2) = @sub - @Waiver + @Fine;
    DECLARE @kept DECIMAL(12,2) = CASE WHEN @Received IS NULL OR @Received > @net THEN @net ELSE ROUND(@Received, 0) END;
    IF @kept < 0 SET @kept = 0;
    IF @kept = 0 AND @Waiver = 0 THROW 50045, 'Enter the amount received.', 1;
    IF @kept > 0 AND ISNULL(@Channel, 'Cash') <> 'Cash' AND ISNULL(@Reference, '') = '' THROW 50046, 'A reference / transaction number is required for this channel.', 1;
    DECLARE @fineKept DECIMAL(12,2) = CASE WHEN @Fine > @kept THEN @kept ELSE @Fine END;
    DECLARE @cash DECIMAL(12,2) = @kept - @fineKept;
    /* waiver: latest fees first */
    ;WITH x AS (SELECT StudentFeeId, Bal, SUM(Bal) OVER (ORDER BY Ord DESC ROWS UNBOUNDED PRECEDING) - Bal AS Before FROM @items)
    UPDATE i SET W = CASE WHEN @Waiver - x.Before <= 0 THEN 0 WHEN @Waiver - x.Before >= x.Bal THEN x.Bal ELSE @Waiver - x.Before END
    FROM @items i JOIN x ON x.StudentFeeId = i.StudentFeeId;
    /* cash: oldest fees first */
    ;WITH x AS (SELECT StudentFeeId, Bal - W AS R, SUM(Bal - W) OVER (ORDER BY Ord ROWS UNBOUNDED PRECEDING) - (Bal - W) AS Before FROM @items)
    UPDATE i SET C = CASE WHEN @cash - x.Before <= 0 THEN 0 WHEN @cash - x.Before >= x.R THEN x.R ELSE @cash - x.Before END
    FROM @items i JOIN x ON x.StudentFeeId = i.StudentFeeId;
    DECLARE @settled DECIMAL(12,2) = (SELECT SUM(W + C) FROM @items);
    DECLARE @year INT = YEAR(GETDATE()), @no VARCHAR(20);
    SELECT @no = 'RCP-' + CAST(@year AS VARCHAR(4)) + '-' + RIGHT('00000' + CAST(ISNULL(MAX(CAST(RIGHT(ReceiptNo, 5) AS INT)), 0) + 1 AS VARCHAR(6)), 5)
    FROM dbo.Receipt WITH (UPDLOCK, HOLDLOCK) WHERE ReceiptNo LIKE 'RCP-' + CAST(@year AS VARCHAR(4)) + '-%';
    INSERT dbo.Receipt (ReceiptNo, StudentId, ReceiptDate, Channel, Reference, SubTotal, Waiver, WaiverReason, Fine, Total, Remarks, CreatedBy)
    VALUES (@no, @StudentId, SYSDATETIME(), CASE WHEN @kept > 0 THEN ISNULL(NULLIF(@Channel, ''), 'Cash') ELSE 'Waiver' END, CASE WHEN @kept > 0 THEN NULLIF(@Reference, '') END,
            @settled, @Waiver, CASE WHEN @Waiver > 0 THEN @WaiverReason END, @fineKept, @settled - @Waiver + @fineKept, NULLIF(@Remarks, ''), @CreatedBy);
    INSERT dbo.ReceiptItem (ReceiptNo, StudentFeeId, Amount) SELECT @no, StudentFeeId, W + C FROM @items WHERE W + C > 0;
    COMMIT;
    SELECT @no AS ReceiptNo;
END
GO
/* Today's collections at the counter (all students) */
CREATE OR ALTER PROCEDURE dbo.usp_Collection_Today AS
BEGIN
    SET NOCOUNT ON;
    SELECT r.ReceiptNo, r.StudentId, s.Name AS StudentName, r.ReceiptDate, r.Channel, r.Total, r.Waiver, r.IsVoid
    FROM dbo.Receipt r JOIN dbo.Student s ON s.StudentId = r.StudentId
    WHERE CAST(r.ReceiptDate AS DATE) = CAST(GETDATE() AS DATE) ORDER BY r.ReceiptDate DESC;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Receipt_Get @ReceiptNo VARCHAR(20) AS
BEGIN
    SET NOCOUNT ON;
    SELECT r.ReceiptNo, r.StudentId, s.Name AS StudentName, c.Name AS ClassName, s.Section, s.Roll, s.Guardian, s.Phone,
           r.ReceiptDate, r.Channel, r.Reference, r.SubTotal, r.Waiver, r.WaiverReason, r.Fine, r.Total, r.Remarks, r.CreatedBy,
           r.IsVoid, r.VoidReason, r.VoidBy, r.VoidAt
    FROM dbo.Receipt r JOIN dbo.Student s ON s.StudentId = r.StudentId JOIN dbo.Class c ON c.ClassId = s.ClassId
    WHERE r.ReceiptNo = @ReceiptNo;
    SELECT h.Name AS FeeHead, sf.FeeYear, sf.FeeMonth, sf.Particulars, ri.Amount
    FROM dbo.ReceiptItem ri JOIN dbo.StudentFee sf ON sf.StudentFeeId = ri.StudentFeeId JOIN dbo.FeeHead h ON h.FeeHeadId = sf.FeeHeadId
    WHERE ri.ReceiptNo = @ReceiptNo ORDER BY sf.FeeYear, ISNULL(sf.FeeMonth, 0), h.SortOrder;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Receipt_ListByStudent @StudentId VARCHAR(10) AS
BEGIN
    SET NOCOUNT ON;
    SELECT r.ReceiptNo, r.ReceiptDate, r.Channel, r.Reference, r.SubTotal, r.Waiver, r.Fine, r.Total, r.CreatedBy, r.IsVoid, r.VoidReason, r.VoidBy, r.VoidAt,
           STUFF((SELECT DISTINCT ', ' + h.Name FROM dbo.ReceiptItem ri JOIN dbo.StudentFee sf ON sf.StudentFeeId = ri.StudentFeeId JOIN dbo.FeeHead h ON h.FeeHeadId = sf.FeeHeadId
                  WHERE ri.ReceiptNo = r.ReceiptNo FOR XML PATH('')), 1, 2, '') AS Heads
    FROM dbo.Receipt r WHERE r.StudentId = @StudentId ORDER BY r.ReceiptDate DESC;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Receipt_Void @ReceiptNo VARCHAR(20), @Reason NVARCHAR(200), @VoidBy NVARCHAR(100) AS
BEGIN
    SET NOCOUNT ON;
    IF ISNULL(@Reason, '') = '' THROW 50050, 'Give a reason for voiding.', 1;
    UPDATE dbo.Receipt SET IsVoid = 1, VoidReason = @Reason, VoidBy = @VoidBy, VoidAt = SYSDATETIME() WHERE ReceiptNo = @ReceiptNo AND IsVoid = 0;
    IF @@ROWCOUNT = 0 THROW 50051, 'Receipt not found or already void.', 1;
END
GO

/* ---------- dashboard & reports ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_Dashboard_Admin AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @year INT = (SELECT CurrentYear FROM dbo.School WHERE SchoolId = 1), @today DATE = CAST(GETDATE() AS DATE);
    SELECT (SELECT COUNT(*) FROM dbo.Student WHERE Status = 'Active') AS ActiveStudents,
           (SELECT COUNT(*) FROM dbo.Staff WHERE Status = 'Active') AS ActiveStaff,
           (SELECT ISNULL(SUM(Total), 0) FROM dbo.Receipt WHERE IsVoid = 0 AND CAST(ReceiptDate AS DATE) = @today) AS TodayCollection,
           (SELECT COUNT(*) FROM dbo.Receipt WHERE IsVoid = 0 AND CAST(ReceiptDate AS DATE) = @today) AS TodayReceipts,
           (SELECT ISNULL(SUM(Total), 0) FROM dbo.Receipt WHERE IsVoid = 0 AND YEAR(ReceiptDate) = YEAR(@today) AND MONTH(ReceiptDate) = MONTH(@today)) AS MonthCollection,
           (SELECT ISNULL(SUM(Total), 0) FROM dbo.Receipt WHERE IsVoid = 0 AND YEAR(ReceiptDate) = @year) AS YearCollection,
           (SELECT ISNULL(SUM(v.Amount - v.Paid), 0) FROM dbo.vw_StudentFee v JOIN dbo.Student s ON s.StudentId = v.StudentId AND s.Status = 'Active' WHERE v.IsDue = 1) AS TotalDue,
           (SELECT COUNT(DISTINCT v.StudentId) FROM dbo.vw_StudentFee v JOIN dbo.Student s ON s.StudentId = v.StudentId AND s.Status = 'Active' WHERE v.IsDue = 1 AND v.IsPaid = 0) AS DueStudents;
    ;WITH m AS (SELECT TOP 12 ROW_NUMBER() OVER (ORDER BY (SELECT 1)) AS Mo FROM sys.objects)
    SELECT m.Mo AS [Month], ISNULL(SUM(r.Total), 0) AS Amount
    FROM m LEFT JOIN dbo.Receipt r ON r.IsVoid = 0 AND YEAR(r.ReceiptDate) = @year AND MONTH(r.ReceiptDate) = m.Mo
    GROUP BY m.Mo ORDER BY m.Mo;
    SELECT TOP 8 r.ReceiptNo, r.ReceiptDate, r.StudentId, s.Name AS StudentName, c.Name AS ClassName, s.Section, r.Channel, r.Total, r.IsVoid
    FROM dbo.Receipt r JOIN dbo.Student s ON s.StudentId = r.StudentId JOIN dbo.Class c ON c.ClassId = s.ClassId
    ORDER BY r.ReceiptDate DESC, r.ReceiptNo DESC;
    SELECT c.Name AS ClassName, c.SortOrder, COUNT(DISTINCT s.StudentId) AS Students, ISNULL(SUM(CASE WHEN v.IsDue = 1 THEN v.Amount - v.Paid END), 0) AS Due
    FROM dbo.Class c LEFT JOIN dbo.Student s ON s.ClassId = c.ClassId AND s.Status = 'Active' LEFT JOIN dbo.vw_StudentFee v ON v.StudentId = s.StudentId
    GROUP BY c.Name, c.SortOrder ORDER BY c.SortOrder;
    SELECT r.Channel, SUM(r.Total) AS Amount, COUNT(*) AS Receipts FROM dbo.Receipt r WHERE r.IsVoid = 0 AND YEAR(r.ReceiptDate) = @year GROUP BY r.Channel ORDER BY Amount DESC;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Report_Collection @From DATE, @To DATE, @ClassId INT = NULL, @Channel NVARCHAR(20) = NULL, @IncludeVoid BIT = 1 AS
BEGIN
    SET NOCOUNT ON;
    SELECT r.ReceiptNo, r.ReceiptDate, r.StudentId, s.Name AS StudentName, c.Name AS ClassName, s.Section, s.Roll, r.Channel, r.Reference,
           r.SubTotal, r.Waiver, r.Fine, r.Total, r.CreatedBy, r.IsVoid, r.VoidReason, r.VoidBy, r.VoidAt
    FROM dbo.Receipt r JOIN dbo.Student s ON s.StudentId = r.StudentId JOIN dbo.Class c ON c.ClassId = s.ClassId
    WHERE CAST(r.ReceiptDate AS DATE) BETWEEN @From AND @To
      AND (@ClassId IS NULL OR s.ClassId = @ClassId) AND (@Channel IS NULL OR r.Channel = @Channel) AND (@IncludeVoid = 1 OR r.IsVoid = 0)
    ORDER BY r.ReceiptDate DESC, r.ReceiptNo DESC;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Report_Due @ClassId INT = NULL, @Section NVARCHAR(30) = NULL AS
BEGIN
    SET NOCOUNT ON;
    SELECT s.StudentId, s.Name, c.Name AS ClassName, c.SortOrder, s.Section, s.Roll, s.Guardian, s.Phone,
           SUM(v.Amount - v.Paid) AS Due, COUNT(DISTINCT CONCAT(v.FeeYear, '-', v.FeeMonth)) AS DueMonths,
           MIN(DATEFROMPARTS(v.FeeYear, ISNULL(v.FeeMonth, 1), 1)) AS DueFrom
    FROM dbo.vw_StudentFee v JOIN dbo.Student s ON s.StudentId = v.StudentId AND s.Status = 'Active' JOIN dbo.Class c ON c.ClassId = s.ClassId
    WHERE v.IsDue = 1 AND v.IsPaid = 0 AND (@ClassId IS NULL OR s.ClassId = @ClassId) AND (@Section IS NULL OR s.Section = @Section)
    GROUP BY s.StudentId, s.Name, c.Name, c.SortOrder, s.Section, s.Roll, s.Guardian, s.Phone
    ORDER BY c.SortOrder, s.Section, s.Roll;
END
GO

/* ---------- exams: subjects, terms, full marks ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_Subject_List @ClassId INT = NULL AS
BEGIN
    SET NOCOUNT ON;
    SELECT sb.SubjectId, sb.ClassId, c.Name AS ClassName, sb.Code, sb.Name, sb.SortOrder, sb.TeacherStaffId, st.Name AS TeacherName
    FROM dbo.Subject sb JOIN dbo.Class c ON c.ClassId = sb.ClassId LEFT JOIN dbo.Staff st ON st.StaffId = sb.TeacherStaffId
    WHERE sb.IsActive = 1 AND (@ClassId IS NULL OR sb.ClassId = @ClassId)
    ORDER BY c.SortOrder, sb.SortOrder, sb.SubjectId;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Subject_Save @SubjectId INT = NULL, @ClassId INT, @Name NVARCHAR(60), @Code VARCHAR(10) = NULL, @TeacherStaffId VARCHAR(10) = NULL AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM dbo.Subject WHERE ClassId = @ClassId AND Name = @Name AND IsActive = 1 AND SubjectId <> ISNULL(@SubjectId, 0))
        THROW 50060, 'This class already has a subject with this name.', 1;
    IF @SubjectId IS NULL
    BEGIN
        /* re-activate a removed subject with the same name */
        SELECT @SubjectId = SubjectId FROM dbo.Subject WHERE ClassId = @ClassId AND Name = @Name AND IsActive = 0;
        IF @SubjectId IS NOT NULL
            UPDATE dbo.Subject SET IsActive = 1, TeacherStaffId = @TeacherStaffId, SortOrder = (SELECT ISNULL(MAX(SortOrder), 0) + 1 FROM dbo.Subject WHERE ClassId = @ClassId) WHERE SubjectId = @SubjectId;
        ELSE
        BEGIN
            DECLARE @base VARCHAR(10) = UPPER(LEFT(REPLACE(ISNULL(NULLIF(@Code, ''), @Name), ' ', ''), 3)), @c VARCHAR(10), @n INT = 2;
            SET @c = @base;
            WHILE EXISTS (SELECT 1 FROM dbo.Subject WHERE ClassId = @ClassId AND Code = @c) BEGIN SET @c = LEFT(@base, 2) + CAST(@n AS VARCHAR(3)); SET @n += 1; END
            INSERT dbo.Subject (ClassId, Code, Name, SortOrder, TeacherStaffId)
            VALUES (@ClassId, @c, @Name, (SELECT ISNULL(MAX(SortOrder), 0) + 1 FROM dbo.Subject WHERE ClassId = @ClassId), @TeacherStaffId);
            SET @SubjectId = SCOPE_IDENTITY();
        END
    END
    ELSE UPDATE dbo.Subject SET Name = @Name, TeacherStaffId = @TeacherStaffId WHERE SubjectId = @SubjectId;
    SELECT @SubjectId AS SubjectId;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Subject_SetTeacher @SubjectId INT, @TeacherStaffId VARCHAR(10) = NULL AS
BEGIN
    SET NOCOUNT ON;
    UPDATE dbo.Subject SET TeacherStaffId = NULLIF(@TeacherStaffId, '') WHERE SubjectId = @SubjectId;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Subject_Remove @SubjectId INT AS
BEGIN
    SET NOCOUNT ON;
    UPDATE dbo.Subject SET IsActive = 0, TeacherStaffId = NULL WHERE SubjectId = @SubjectId;     -- marks are kept
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Subject_Move @SubjectId INT, @Direction INT AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @cls INT, @ord INT, @other INT, @otherOrd INT;
    SELECT @cls = ClassId, @ord = SortOrder FROM dbo.Subject WHERE SubjectId = @SubjectId;
    IF @Direction < 0
        SELECT TOP 1 @other = SubjectId, @otherOrd = SortOrder FROM dbo.Subject WHERE ClassId = @cls AND IsActive = 1 AND SortOrder < @ord ORDER BY SortOrder DESC;
    ELSE
        SELECT TOP 1 @other = SubjectId, @otherOrd = SortOrder FROM dbo.Subject WHERE ClassId = @cls AND IsActive = 1 AND SortOrder > @ord ORDER BY SortOrder;
    IF @other IS NULL RETURN;
    UPDATE dbo.Subject SET SortOrder = @otherOrd WHERE SubjectId = @SubjectId;
    UPDATE dbo.Subject SET SortOrder = @ord WHERE SubjectId = @other;
END
GO
/* Copy the subject list (and teachers) of one class to another; existing subjects of the target are removed. */
CREATE OR ALTER PROCEDURE dbo.usp_Subject_CopyToClass @FromClassId INT, @ToClassId INT, @WithTeachers BIT = 1 AS
BEGIN
    SET NOCOUNT ON;
    UPDATE t SET IsActive = 0, TeacherStaffId = NULL FROM dbo.Subject t
    WHERE t.ClassId = @ToClassId AND NOT EXISTS (SELECT 1 FROM dbo.Subject f WHERE f.ClassId = @FromClassId AND f.IsActive = 1 AND f.Code = t.Code);
    MERGE dbo.Subject AS t
    USING (SELECT Code, Name, SortOrder, TeacherStaffId FROM dbo.Subject WHERE ClassId = @FromClassId AND IsActive = 1) AS f
    ON t.ClassId = @ToClassId AND t.Code = f.Code
    WHEN MATCHED THEN UPDATE SET Name = f.Name, SortOrder = f.SortOrder, IsActive = 1, TeacherStaffId = CASE WHEN @WithTeachers = 1 THEN f.TeacherStaffId ELSE t.TeacherStaffId END
    WHEN NOT MATCHED THEN INSERT (ClassId, Code, Name, SortOrder, TeacherStaffId) VALUES (@ToClassId, f.Code, f.Name, f.SortOrder, CASE WHEN @WithTeachers = 1 THEN f.TeacherStaffId END);
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Term_List @Year INT = NULL AS
BEGIN
    SET NOCOUNT ON;
    /* a sheet = one examined subject (full mark > 0) of one class the term is held for; done when every active student has a mark */
    WITH sheet AS (
        SELECT t.TermId,
               CASE WHEN n.Students > 0 AND (SELECT COUNT(*) FROM dbo.Mark m WHERE m.TermId = t.TermId AND m.SubjectId = sb.SubjectId) >= n.Students THEN 1 ELSE 0 END AS Done
        FROM dbo.ExamTerm t
        JOIN dbo.Class c ON NOT EXISTS (SELECT 1 FROM dbo.ExamTermClass x WHERE x.TermId = t.TermId)
                         OR EXISTS (SELECT 1 FROM dbo.ExamTermClass x WHERE x.TermId = t.TermId AND x.ClassId = c.ClassId)
        JOIN dbo.Subject sb ON sb.ClassId = c.ClassId AND sb.IsActive = 1
        LEFT JOIN dbo.FullMark fm ON fm.TermId = t.TermId AND fm.SubjectId = sb.SubjectId
        CROSS APPLY (SELECT COUNT(*) AS Students FROM dbo.Student s WHERE s.ClassId = c.ClassId AND s.Status = 'Active' AND s.SessionYear = t.ExamYear) n
        WHERE (@Year IS NULL OR t.ExamYear = @Year) AND ISNULL(fm.FullMarks, 1) > 0
    )
    SELECT t.TermId, t.Name, t.ExamYear, t.ExamDate, t.IsOpen, t.IsPublished, t.SortOrder,
           (SELECT COUNT(*) FROM dbo.Mark m WHERE m.TermId = t.TermId) AS MarkCount,
           (SELECT STRING_AGG(CAST(x.ClassId AS VARCHAR(10)), ',') WITHIN GROUP (ORDER BY c.SortOrder) FROM dbo.ExamTermClass x JOIN dbo.Class c ON c.ClassId = x.ClassId WHERE x.TermId = t.TermId) AS ClassCsv,
           (SELECT STRING_AGG(c.Name, ', ') WITHIN GROUP (ORDER BY c.SortOrder) FROM dbo.ExamTermClass x JOIN dbo.Class c ON c.ClassId = x.ClassId WHERE x.TermId = t.TermId) AS ClassNames,
           (SELECT COUNT(*) FROM sheet WHERE sheet.TermId = t.TermId) AS SheetsTotal,
           (SELECT ISNULL(SUM(Done), 0) FROM sheet WHERE sheet.TermId = t.TermId) AS SheetsDone
    FROM dbo.ExamTerm t WHERE @Year IS NULL OR t.ExamYear = @Year ORDER BY t.ExamYear, t.SortOrder, t.TermId;
END
GO
/* @ClassCsv: NULL = keep the class list, '' = all classes, '3,4,5' = only these classes */
CREATE OR ALTER PROCEDURE dbo.usp_Term_Save @TermId INT = NULL, @Name NVARCHAR(60), @ExamDate DATE = NULL, @IsOpen BIT = 1, @IsPublished BIT = 0, @CopyFullMarksFrom INT = NULL, @ClassCsv VARCHAR(400) = NULL AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @year INT = (SELECT CurrentYear FROM dbo.School WHERE SchoolId = 1);
    IF @TermId IS NOT NULL SELECT @year = ExamYear FROM dbo.ExamTerm WHERE TermId = @TermId;
    IF EXISTS (SELECT 1 FROM dbo.ExamTerm WHERE Name = @Name AND ExamYear = @year AND TermId <> ISNULL(@TermId, 0)) THROW 50070, 'An exam with this name already exists this year.', 1;
    BEGIN TRAN;
    IF @TermId IS NULL
    BEGIN
        INSERT dbo.ExamTerm (Name, ExamYear, ExamDate, IsOpen, IsPublished, SortOrder)
        VALUES (@Name, @year, @ExamDate, @IsOpen, @IsPublished, (SELECT ISNULL(MAX(SortOrder), 0) + 1 FROM dbo.ExamTerm WHERE ExamYear = @year));
        SET @TermId = SCOPE_IDENTITY();
        IF @CopyFullMarksFrom IS NOT NULL
            INSERT dbo.FullMark (TermId, SubjectId, FullMarks, PassMarks) SELECT @TermId, SubjectId, FullMarks, PassMarks FROM dbo.FullMark WHERE TermId = @CopyFullMarksFrom;
    END
    ELSE UPDATE dbo.ExamTerm SET Name = @Name, ExamDate = @ExamDate, IsOpen = @IsOpen, IsPublished = @IsPublished WHERE TermId = @TermId;
    IF @ClassCsv IS NOT NULL
    BEGIN
        DELETE dbo.ExamTermClass WHERE TermId = @TermId;
        INSERT dbo.ExamTermClass (TermId, ClassId)
        SELECT DISTINCT @TermId, c.ClassId FROM STRING_SPLIT(@ClassCsv, ',') v JOIN dbo.Class c ON c.ClassId = TRY_CAST(v.value AS INT);
    END
    COMMIT;
    SELECT @TermId AS TermId;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Term_Delete @TermId INT AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM dbo.Mark WHERE TermId = @TermId) THROW 50071, 'Marks have been entered for this exam. Close it instead of deleting.', 1;
    DELETE dbo.ExamTermClass WHERE TermId = @TermId;
    DELETE dbo.FullMark WHERE TermId = @TermId;
    DELETE dbo.ExamTerm WHERE TermId = @TermId;
END
GO
/* Full marks of a class's subjects in a term (default 100 / 33, or 50 / 17 for the first three classes). */
CREATE OR ALTER PROCEDURE dbo.usp_FullMark_List @TermId INT, @ClassId INT AS
BEGIN
    SET NOCOUNT ON;
    SELECT sb.SubjectId, sb.Code, sb.Name, sb.TeacherStaffId, st.Name AS TeacherName,
           ISNULL(fm.FullMarks, CASE WHEN c.SortOrder <= 3 THEN 50 ELSE 100 END) AS FullMarks,
           ISNULL(fm.PassMarks, CASE WHEN c.SortOrder <= 3 THEN 17 ELSE 33 END) AS PassMarks,
           (SELECT COUNT(*) FROM dbo.Mark m WHERE m.TermId = @TermId AND m.SubjectId = sb.SubjectId) AS Entered,
           (SELECT COUNT(*) FROM dbo.Student s WHERE s.ClassId = sb.ClassId AND s.Status = 'Active' AND s.SessionYear = (SELECT ExamYear FROM dbo.ExamTerm WHERE TermId = @TermId)) AS Students
    FROM dbo.Subject sb JOIN dbo.Class c ON c.ClassId = sb.ClassId
    LEFT JOIN dbo.FullMark fm ON fm.TermId = @TermId AND fm.SubjectId = sb.SubjectId
    LEFT JOIN dbo.Staff st ON st.StaffId = sb.TeacherStaffId
    WHERE sb.ClassId = @ClassId AND sb.IsActive = 1
    ORDER BY sb.SortOrder, sb.SubjectId;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_FullMark_Save @TermId INT, @SubjectId INT, @FullMarks DECIMAL(6,2), @PassMarks DECIMAL(6,2) AS
BEGIN
    SET NOCOUNT ON;
    IF @FullMarks < 0 OR @PassMarks < 0 OR @PassMarks > @FullMarks THROW 50080, 'Pass mark must be between 0 and the full mark.', 1;
    MERGE dbo.FullMark AS t USING (SELECT @TermId AS TermId, @SubjectId AS SubjectId) AS s ON t.TermId = s.TermId AND t.SubjectId = s.SubjectId
    WHEN MATCHED THEN UPDATE SET FullMarks = @FullMarks, PassMarks = @PassMarks
    WHEN NOT MATCHED THEN INSERT (TermId, SubjectId, FullMarks, PassMarks) VALUES (@TermId, @SubjectId, @FullMarks, @PassMarks);
END
GO

/* ---------- exams: marks ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_Teacher_Subjects @StaffId VARCHAR(10), @TermId INT = NULL AS
BEGIN
    SET NOCOUNT ON;
    SELECT sb.SubjectId, sb.ClassId, c.Name AS ClassName, c.SortOrder, sb.Code, sb.Name,
           (SELECT COUNT(*) FROM dbo.Mark m WHERE m.TermId = @TermId AND m.SubjectId = sb.SubjectId) AS Entered,
           (SELECT COUNT(*) FROM dbo.Student s WHERE s.ClassId = sb.ClassId AND s.Status = 'Active' AND s.SessionYear = (SELECT CurrentYear FROM dbo.School WHERE SchoolId = 1)) AS Students
    FROM dbo.Subject sb JOIN dbo.Class c ON c.ClassId = sb.ClassId
    WHERE sb.TeacherStaffId = @StaffId AND sb.IsActive = 1
    ORDER BY c.SortOrder, sb.SortOrder;
END
GO
CREATE OR ALTER PROCEDURE dbo.usp_Mark_Sheet @TermId INT, @SubjectId INT, @Section NVARCHAR(30) = NULL AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @cls INT = (SELECT ClassId FROM dbo.Subject WHERE SubjectId = @SubjectId), @year INT = (SELECT ExamYear FROM dbo.ExamTerm WHERE TermId = @TermId);
    SELECT t.TermId, t.Name AS TermName, t.IsOpen, t.IsPublished, sb.SubjectId, sb.Name AS SubjectName, sb.ClassId, c.Name AS ClassName, sb.TeacherStaffId, st.Name AS TeacherName,
           ISNULL(fm.FullMarks, CASE WHEN c.SortOrder <= 3 THEN 50 ELSE 100 END) AS FullMarks,
           ISNULL(fm.PassMarks, CASE WHEN c.SortOrder <= 3 THEN 17 ELSE 33 END) AS PassMarks,
           (SELECT MAX(EnteredAt) FROM dbo.Mark WHERE TermId = @TermId AND SubjectId = @SubjectId) AS LastSavedAt,
           (SELECT TOP 1 EnteredBy FROM dbo.Mark WHERE TermId = @TermId AND SubjectId = @SubjectId ORDER BY EnteredAt DESC) AS LastSavedBy
    FROM dbo.ExamTerm t CROSS JOIN dbo.Subject sb JOIN dbo.Class c ON c.ClassId = sb.ClassId
    LEFT JOIN dbo.FullMark fm ON fm.TermId = t.TermId AND fm.SubjectId = sb.SubjectId
    LEFT JOIN dbo.Staff st ON st.StaffId = sb.TeacherStaffId
    WHERE t.TermId = @TermId AND sb.SubjectId = @SubjectId;
    SELECT s.StudentId, s.Name, y.Section, y.Roll, m.Marks, ISNULL(m.IsAbsent, 0) AS IsAbsent, CAST(CASE WHEN m.StudentId IS NULL THEN 0 ELSE 1 END AS BIT) AS HasMark
    FROM dbo.vw_StudentYear y JOIN dbo.Student s ON s.StudentId = y.StudentId
    LEFT JOIN dbo.Mark m ON m.TermId = @TermId AND m.SubjectId = @SubjectId AND m.StudentId = s.StudentId
    WHERE y.ClassId = @cls AND y.SessionYear = @year AND (@Section IS NULL OR y.Section = @Section)
    ORDER BY y.Section, y.Roll;
END
GO
/* Save marks of a subject. Rows with Marks NULL and IsAbsent 0 clear the student's mark. */
CREATE OR ALTER PROCEDURE dbo.usp_Mark_Save @TermId INT, @SubjectId INT, @Marks dbo.MarkList READONLY, @EnteredBy NVARCHAR(100) AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @full DECIMAL(6,2) = ISNULL((SELECT FullMarks FROM dbo.FullMark WHERE TermId = @TermId AND SubjectId = @SubjectId),
        (SELECT CASE WHEN c.SortOrder <= 3 THEN 50 ELSE 100 END FROM dbo.Subject sb JOIN dbo.Class c ON c.ClassId = sb.ClassId WHERE sb.SubjectId = @SubjectId));
    IF EXISTS (SELECT 1 FROM @Marks WHERE Marks < 0 OR Marks > @full) THROW 50090, 'A mark is outside 0 and the full mark.', 1;
    BEGIN TRAN;
    DELETE m FROM dbo.Mark m JOIN @Marks x ON x.StudentId = m.StudentId WHERE m.TermId = @TermId AND m.SubjectId = @SubjectId AND x.Marks IS NULL AND x.IsAbsent = 0;
    MERGE dbo.Mark AS t
    USING (SELECT StudentId, Marks, IsAbsent FROM @Marks WHERE Marks IS NOT NULL OR IsAbsent = 1) AS s
    ON t.TermId = @TermId AND t.SubjectId = @SubjectId AND t.StudentId = s.StudentId
    WHEN MATCHED AND (ISNULL(t.Marks, -1) <> ISNULL(s.Marks, -1) OR t.IsAbsent <> s.IsAbsent) THEN
        UPDATE SET Marks = CASE WHEN s.IsAbsent = 1 THEN NULL ELSE s.Marks END, IsAbsent = s.IsAbsent, EnteredBy = @EnteredBy, EnteredAt = SYSDATETIME()
    WHEN NOT MATCHED THEN
        INSERT (TermId, SubjectId, StudentId, Marks, IsAbsent, EnteredBy) VALUES (@TermId, @SubjectId, s.StudentId, CASE WHEN s.IsAbsent = 1 THEN NULL ELSE s.Marks END, s.IsAbsent, @EnteredBy);
    COMMIT;
    SELECT COUNT(*) AS Saved FROM dbo.Mark WHERE TermId = @TermId AND SubjectId = @SubjectId;
END
GO
/* Everything needed to compute a class's results (GPA, grade and positions are computed in the app). */
CREATE OR ALTER PROCEDURE dbo.usp_Result_Data @TermId INT, @ClassId INT AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @year INT = (SELECT ExamYear FROM dbo.ExamTerm WHERE TermId = @TermId);
    SELECT s.StudentId, s.Name, y.Section, y.Roll, s.Guardian, s.Relation, y.SessionYear, c.Name AS ClassName, ct.Name AS ClassTeacher
    FROM dbo.vw_StudentYear y JOIN dbo.Student s ON s.StudentId = y.StudentId JOIN dbo.Class c ON c.ClassId = y.ClassId
    LEFT JOIN dbo.ClassTeacher cth ON cth.ClassId = y.ClassId AND cth.Section = y.Section AND cth.ShiftId = s.ShiftId LEFT JOIN dbo.Staff ct ON ct.StaffId = cth.StaffId
    WHERE y.ClassId = @ClassId AND y.SessionYear = @year
    ORDER BY y.Section, y.Roll;
    EXEC dbo.usp_FullMark_List @TermId, @ClassId;
    SELECT m.SubjectId, m.StudentId, m.Marks, m.IsAbsent
    FROM dbo.Mark m JOIN dbo.Subject sb ON sb.SubjectId = m.SubjectId AND sb.ClassId = @ClassId AND sb.IsActive = 1
    WHERE m.TermId = @TermId;
END
GO
GO

CREATE OR ALTER PROCEDURE dbo.usp_FeeHead_SetActive @FeeHeadId INT, @IsActive BIT AS
BEGIN
    SET NOCOUNT ON;
    UPDATE dbo.FeeHead SET IsActive = @IsActive WHERE FeeHeadId = @FeeHeadId;
    EXEC dbo.usp_Fee_EnsureAll;
END
GO

CREATE OR ALTER PROCEDURE dbo.usp_FeeHead_Delete @FeeHeadId INT AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF EXISTS (SELECT 1 FROM dbo.StudentFee sf JOIN dbo.ReceiptItem ri ON ri.StudentFeeId = sf.StudentFeeId WHERE sf.FeeHeadId = @FeeHeadId)
        THROW 50025, 'Fees of this component were already collected. Deactivate it instead of deleting.', 1;
    BEGIN TRAN;
    DELETE dbo.StudentFee WHERE FeeHeadId = @FeeHeadId;
    DELETE dbo.ClassFee WHERE FeeHeadId = @FeeHeadId;
    DELETE dbo.CategoryFee WHERE FeeHeadId = @FeeHeadId;
    DELETE dbo.StudentFeeOverride WHERE FeeHeadId = @FeeHeadId;
    DELETE dbo.FeeHeadMonth WHERE FeeHeadId = @FeeHeadId;
    DELETE dbo.FeeHead WHERE FeeHeadId = @FeeHeadId;
    COMMIT;
END
GO
