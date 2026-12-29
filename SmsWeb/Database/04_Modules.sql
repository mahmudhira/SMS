/* =========================================================================
   Olympious SMS – tables for staff salary, expenditure, attendance, holidays,
   payable months and promotion. Safe to re-run: each object is created only
   when it is missing, so an existing database is upgraded in place.
   ========================================================================= */
SET NOCOUNT ON;
GO

/* ---------- salary revisions (a staff member's basic salary over time) ---------- */
IF OBJECT_ID('dbo.StaffSalary') IS NULL
CREATE TABLE dbo.StaffSalary (
    StaffSalaryId INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_StaffSalary PRIMARY KEY,
    StaffId       VARCHAR(10)   NOT NULL CONSTRAINT FK_StaffSalary_Staff REFERENCES dbo.Staff(StaffId),
    Amount        DECIMAL(12,2) NOT NULL,
    EffectiveDate DATE          NOT NULL,
    Note          NVARCHAR(150) NULL,
    CreatedBy     NVARCHAR(100) NULL,
    CreatedAt     DATETIME2(0)  NOT NULL CONSTRAINT DF_StaffSalary_CreatedAt DEFAULT SYSDATETIME(),
    CONSTRAINT UQ_StaffSalary UNIQUE (StaffId, EffectiveDate)
);
GO

/* ---------- expenditure ---------- */
IF OBJECT_ID('dbo.ExpenseCategory') IS NULL
CREATE TABLE dbo.ExpenseCategory (
    CategoryId INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_ExpenseCategory PRIMARY KEY,
    Name       NVARCHAR(50) NOT NULL CONSTRAINT UQ_ExpenseCategory_Name UNIQUE,
    IsSystem   BIT          NOT NULL CONSTRAINT DF_ExpenseCategory_IsSystem DEFAULT 0,   -- Salary: posted only from Salary Payment
    SortOrder  INT          NOT NULL CONSTRAINT DF_ExpenseCategory_Sort DEFAULT 100
);
GO
IF OBJECT_ID('dbo.Expense') IS NULL
CREATE TABLE dbo.Expense (
    ExpenseId   VARCHAR(20)   NOT NULL CONSTRAINT PK_Expense PRIMARY KEY,          -- EXP-2026-0001
    ExpenseDate DATE          NOT NULL,
    CategoryId  INT           NOT NULL CONSTRAINT FK_Expense_Category REFERENCES dbo.ExpenseCategory(CategoryId),
    Amount      DECIMAL(12,2) NOT NULL CONSTRAINT CK_Expense_Amount CHECK (Amount > 0),
    Remarks     NVARCHAR(250) NOT NULL,
    Channel     NVARCHAR(20)  NOT NULL CONSTRAINT DF_Expense_Channel DEFAULT 'Cash',
    Voucher     NVARCHAR(50)  NULL,
    IsAuto      BIT           NOT NULL CONSTRAINT DF_Expense_IsAuto DEFAULT 0,      -- created by Salary Payment
    CreatedBy   NVARCHAR(100) NULL,
    CreatedAt   DATETIME2(0)  NOT NULL CONSTRAINT DF_Expense_CreatedAt DEFAULT SYSDATETIME(),
    EditedAt    DATETIME2(0)  NULL,
    IsVoid      BIT           NOT NULL CONSTRAINT DF_Expense_IsVoid DEFAULT 0,
    VoidReason  NVARCHAR(200) NULL,
    VoidBy      NVARCHAR(100) NULL,
    VoidAt      DATETIME2(0)  NULL
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_Expense_Date')
    CREATE INDEX IX_Expense_Date ON dbo.Expense(ExpenseDate) INCLUDE (CategoryId, Amount, IsVoid);
GO

/* ---------- salary payments (each one also posts an Expense in category Salary) ---------- */
IF OBJECT_ID('dbo.SalaryPayment') IS NULL
CREATE TABLE dbo.SalaryPayment (
    SalaryPaymentId INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_SalaryPayment PRIMARY KEY,
    StaffId     VARCHAR(10)   NOT NULL CONSTRAINT FK_SalaryPayment_Staff REFERENCES dbo.Staff(StaffId),
    PayYear     INT           NOT NULL,
    PayMonth    TINYINT       NOT NULL CONSTRAINT CK_SalaryPayment_Month CHECK (PayMonth BETWEEN 1 AND 12),
    Basic       DECIMAL(12,2) NOT NULL,
    Bonus       DECIMAL(12,2) NOT NULL CONSTRAINT DF_SalaryPayment_Bonus DEFAULT 0,
    Deduction   DECIMAL(12,2) NOT NULL CONSTRAINT DF_SalaryPayment_Ded DEFAULT 0,
    Net         AS (Basic + Bonus - Deduction) PERSISTED,
    Note        NVARCHAR(150) NULL,
    PayDate     DATE          NOT NULL,
    Channel     NVARCHAR(20)  NOT NULL,
    Voucher     NVARCHAR(50)  NULL,
    ExpenseId   VARCHAR(20)   NULL CONSTRAINT FK_SalaryPayment_Expense REFERENCES dbo.Expense(ExpenseId),
    PaidBy      NVARCHAR(100) NULL,
    CreatedAt   DATETIME2(0)  NOT NULL CONSTRAINT DF_SalaryPayment_CreatedAt DEFAULT SYSDATETIME(),
    IsVoid      BIT           NOT NULL CONSTRAINT DF_SalaryPayment_IsVoid DEFAULT 0,
    VoidReason  NVARCHAR(200) NULL,
    VoidBy      NVARCHAR(100) NULL,
    VoidAt      DATETIME2(0)  NULL
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_SalaryPayment_Month')
    CREATE UNIQUE INDEX UX_SalaryPayment_Month ON dbo.SalaryPayment(StaffId, PayYear, PayMonth) WHERE IsVoid = 0;   -- one live payment per month
GO

/* ---------- holiday calendar (Friday and Saturday are weekends) ---------- */
IF OBJECT_ID('dbo.Holiday') IS NULL
CREATE TABLE dbo.Holiday (
    HolidayDate DATE          NOT NULL CONSTRAINT PK_Holiday PRIMARY KEY,
    Title       NVARCHAR(100) NOT NULL,
    HolidayType NVARCHAR(30)  NOT NULL CONSTRAINT DF_Holiday_Type DEFAULT 'Other',
    CreatedBy   NVARCHAR(100) NULL
);
GO

/* ---------- attendance: P = Present, A = Absent, L = Late, V = Leave ---------- */
IF OBJECT_ID('dbo.StudentAttendance') IS NULL
CREATE TABLE dbo.StudentAttendance (
    AttDate   DATE         NOT NULL,
    StudentId VARCHAR(10)  NOT NULL CONSTRAINT FK_StudentAtt_Student REFERENCES dbo.Student(StudentId),
    ClassId   INT          NOT NULL,
    Section   CHAR(1)      NOT NULL,
    Status    CHAR(1)      NOT NULL CONSTRAINT CK_StudentAtt_Status CHECK (Status IN ('P','A','L','V')),
    MarkedBy  NVARCHAR(100) NULL,
    MarkedAt  DATETIME2(0) NOT NULL CONSTRAINT DF_StudentAtt_MarkedAt DEFAULT SYSDATETIME(),
    CONSTRAINT PK_StudentAttendance PRIMARY KEY (AttDate, StudentId)
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_StudentAtt_Class')
    CREATE INDEX IX_StudentAtt_Class ON dbo.StudentAttendance(ClassId, Section, AttDate);
GO
IF OBJECT_ID('dbo.StaffAttendance') IS NULL
CREATE TABLE dbo.StaffAttendance (
    AttDate  DATE         NOT NULL,
    StaffId  VARCHAR(10)  NOT NULL CONSTRAINT FK_StaffAtt_Staff REFERENCES dbo.Staff(StaffId),
    Status   CHAR(1)      NOT NULL CONSTRAINT CK_StaffAtt_Status CHECK (Status IN ('P','A','L','V')),
    InTime   TIME(0)      NULL,
    IsSelf   BIT          NOT NULL CONSTRAINT DF_StaffAtt_IsSelf DEFAULT 0,     -- teacher checked in from their own login
    MarkedBy NVARCHAR(100) NULL,
    MarkedAt DATETIME2(0) NOT NULL CONSTRAINT DF_StaffAtt_MarkedAt DEFAULT SYSDATETIME(),
    CONSTRAINT PK_StaffAttendance PRIMARY KEY (AttDate, StaffId)
);
GO

/* ---------- payable months: which months a class (or one student) pays monthly fees ---------- */
IF OBJECT_ID('dbo.ClassPayableMonth') IS NULL
CREATE TABLE dbo.ClassPayableMonth (
    ClassId  INT     NOT NULL CONSTRAINT FK_ClassPayableMonth_Class REFERENCES dbo.Class(ClassId),
    FeeMonth TINYINT NOT NULL CONSTRAINT CK_ClassPayableMonth CHECK (FeeMonth BETWEEN 1 AND 12),
    CONSTRAINT PK_ClassPayableMonth PRIMARY KEY (ClassId, FeeMonth)
);
GO
IF OBJECT_ID('dbo.StudentPayableMonth') IS NULL
CREATE TABLE dbo.StudentPayableMonth (
    StudentId VARCHAR(10) NOT NULL CONSTRAINT FK_StudentPayableMonth_Student REFERENCES dbo.Student(StudentId),
    FeeMonth  TINYINT     NOT NULL CONSTRAINT CK_StudentPayableMonth CHECK (FeeMonth BETWEEN 1 AND 12),
    CONSTRAINT PK_StudentPayableMonth PRIMARY KEY (StudentId, FeeMonth)
);
GO
IF COL_LENGTH('dbo.Student', 'CustomMonths') IS NULL
    ALTER TABLE dbo.Student ADD CustomMonths BIT NOT NULL CONSTRAINT DF_Student_CustomMonths DEFAULT 0;
GO

/* ---------- promotion: the class a student had in each past session ---------- */
IF OBJECT_ID('dbo.StudentHistory') IS NULL
CREATE TABLE dbo.StudentHistory (
    StudentId   VARCHAR(10)   NOT NULL CONSTRAINT FK_StudentHistory_Student REFERENCES dbo.Student(StudentId),
    SessionYear INT           NOT NULL,
    ClassId     INT           NOT NULL CONSTRAINT FK_StudentHistory_Class REFERENCES dbo.Class(ClassId),
    Section     CHAR(1)       NOT NULL,
    Roll        INT           NOT NULL,
    Outcome     NVARCHAR(20)  NOT NULL,              -- Promoted / Completed
    ToClassId   INT           NULL,
    DueAtPromotion DECIMAL(12,2) NOT NULL CONSTRAINT DF_StudentHistory_Due DEFAULT 0,
    OverrideReason NVARCHAR(200) NULL,
    CreatedBy   NVARCHAR(100) NULL,
    CreatedAt   DATETIME2(0)  NOT NULL CONSTRAINT DF_StudentHistory_CreatedAt DEFAULT SYSDATETIME(),
    CONSTRAINT PK_StudentHistory PRIMARY KEY (StudentId, SessionYear)
);
GO

/* ---------- table types for bulk saves ---------- */
IF TYPE_ID('dbo.AttList') IS NULL
    CREATE TYPE dbo.AttList AS TABLE (Id VARCHAR(10) NOT NULL PRIMARY KEY, Status CHAR(1) NOT NULL, InTime TIME(0) NULL);
GO
IF TYPE_ID('dbo.SalaryList') IS NULL
    CREATE TYPE dbo.SalaryList AS TABLE (StaffId VARCHAR(10) NOT NULL PRIMARY KEY, Bonus DECIMAL(12,2) NOT NULL, Deduction DECIMAL(12,2) NOT NULL, Note NVARCHAR(150) NULL);
GO
IF TYPE_ID('dbo.MonthList') IS NULL
    CREATE TYPE dbo.MonthList AS TABLE (Mo TINYINT NOT NULL PRIMARY KEY);
GO

/* =========================================================================
   Template parity: student category, parents, photo, fee components and fee rules
   ========================================================================= */
IF OBJECT_ID('dbo.StudentCategory') IS NULL
CREATE TABLE dbo.StudentCategory (
    CategoryId INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_StudentCategory PRIMARY KEY,
    Name       NVARCHAR(40) NOT NULL CONSTRAINT UQ_StudentCategory_Name UNIQUE,
    SortOrder  INT          NOT NULL CONSTRAINT DF_StudentCategory_Sort DEFAULT 0
);
GO
IF COL_LENGTH('dbo.Student', 'FatherName') IS NULL ALTER TABLE dbo.Student ADD FatherName NVARCHAR(100) NULL;
IF COL_LENGTH('dbo.Student', 'MotherName') IS NULL ALTER TABLE dbo.Student ADD MotherName NVARCHAR(100) NULL;
IF COL_LENGTH('dbo.Student', 'CategoryId') IS NULL ALTER TABLE dbo.Student ADD CategoryId INT NULL CONSTRAINT FK_Student_Category REFERENCES dbo.StudentCategory(CategoryId);
IF COL_LENGTH('dbo.Student', 'PhotoPath') IS NULL ALTER TABLE dbo.Student ADD PhotoPath NVARCHAR(200) NULL;
IF COL_LENGTH('dbo.Student', 'InactiveNote') IS NULL ALTER TABLE dbo.Student ADD InactiveNote NVARCHAR(250) NULL;
IF COL_LENGTH('dbo.Student', 'InactiveDate') IS NULL ALTER TABLE dbo.Student ADD InactiveDate DATE NULL;
IF COL_LENGTH('dbo.Student', 'AdmissionSession') IS NULL ALTER TABLE dbo.Student ADD AdmissionSession INT NULL;
GO
IF COL_LENGTH('dbo.FeeHead', 'Code') IS NULL ALTER TABLE dbo.FeeHead ADD Code VARCHAR(5) NULL;
IF COL_LENGTH('dbo.FeeHead', 'Description') IS NULL ALTER TABLE dbo.FeeHead ADD Description NVARCHAR(250) NULL;
IF COL_LENGTH('dbo.FeeHead', 'DueDay') IS NULL ALTER TABLE dbo.FeeHead ADD DueDay TINYINT NOT NULL CONSTRAINT DF_FeeHead_DueDay DEFAULT 10;
IF COL_LENGTH('dbo.FeeHead', 'LateFine') IS NULL ALTER TABLE dbo.FeeHead ADD LateFine DECIMAL(12,2) NOT NULL CONSTRAINT DF_FeeHead_LateFine DEFAULT 0;
GO
/* months a periodic fee head is charged in, e.g. Exam Fee → Apr, Aug, Nov */
IF OBJECT_ID('dbo.FeeHeadMonth') IS NULL
CREATE TABLE dbo.FeeHeadMonth (
    FeeHeadId INT     NOT NULL CONSTRAINT FK_FeeHeadMonth_Head REFERENCES dbo.FeeHead(FeeHeadId),
    FeeMonth  TINYINT NOT NULL CONSTRAINT CK_FeeHeadMonth CHECK (FeeMonth BETWEEN 1 AND 12),
    CONSTRAINT PK_FeeHeadMonth PRIMARY KEY (FeeHeadId, FeeMonth)
);
GO
/* Category rules: ClassId NULL = every class of the category, otherwise one class + category.
   Amount 0 is a real amount (e.g. Scholarship tuition free). */
IF OBJECT_ID('dbo.CategoryFee') IS NULL
CREATE TABLE dbo.CategoryFee (
    CategoryFeeId INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_CategoryFee PRIMARY KEY,
    FeeHeadId  INT           NOT NULL CONSTRAINT FK_CategoryFee_Head REFERENCES dbo.FeeHead(FeeHeadId),
    CategoryId INT           NOT NULL CONSTRAINT FK_CategoryFee_Category REFERENCES dbo.StudentCategory(CategoryId),
    ClassId    INT           NULL CONSTRAINT FK_CategoryFee_Class REFERENCES dbo.Class(ClassId),
    FeeMonth   TINYINT       NULL,
    Amount     DECIMAL(12,2) NOT NULL CONSTRAINT CK_CategoryFee_Amount CHECK (Amount >= 0),
    CONSTRAINT UQ_CategoryFee UNIQUE (FeeHeadId, CategoryId, ClassId, FeeMonth)
);
GO
/* Student-specific amount for one fee head (wins over every rule) */
IF OBJECT_ID('dbo.StudentFeeOverride') IS NULL
CREATE TABLE dbo.StudentFeeOverride (
    StudentId VARCHAR(10)   NOT NULL CONSTRAINT FK_StudentFeeOverride_Student REFERENCES dbo.Student(StudentId),
    FeeHeadId INT           NOT NULL CONSTRAINT FK_StudentFeeOverride_Head REFERENCES dbo.FeeHead(FeeHeadId),
    Amount    DECIMAL(12,2) NOT NULL CONSTRAINT CK_StudentFeeOverride_Amount CHECK (Amount >= 0),
    CONSTRAINT PK_StudentFeeOverride PRIMARY KEY (StudentId, FeeHeadId)
);
GO
IF TYPE_ID('dbo.FeeOverrideList') IS NULL
    CREATE TYPE dbo.FeeOverrideList AS TABLE (FeeHeadId INT NOT NULL PRIMARY KEY, Amount DECIMAL(12,2) NOT NULL);
GO
IF TYPE_ID('dbo.FeeRuleList') IS NULL
    CREATE TYPE dbo.FeeRuleList AS TABLE (Scope VARCHAR(10) NOT NULL, FeeHeadId INT NOT NULL, ClassId INT NULL, CategoryId INT NULL, FeeMonth TINYINT NULL, Amount DECIMAL(12,2) NULL);
GO

/* waiver reason + details (template: reason list + note) */
IF COL_LENGTH('dbo.Receipt', 'WaiverReason') < 500 ALTER TABLE dbo.Receipt ALTER COLUMN WaiverReason NVARCHAR(250) NULL;
GO

/* exam terms held for some classes only (no rows = all classes) */
IF OBJECT_ID('dbo.ExamTermClass') IS NULL
CREATE TABLE dbo.ExamTermClass (
    TermId  INT NOT NULL CONSTRAINT FK_ExamTermClass_Term REFERENCES dbo.ExamTerm(TermId),
    ClassId INT NOT NULL CONSTRAINT FK_ExamTermClass_Class REFERENCES dbo.Class(ClassId),
    CONSTRAINT PK_ExamTermClass PRIMARY KEY (TermId, ClassId)
);
GO

/* adhoc fee batches: one upload or manual entry = one batch (Upload History) */
IF OBJECT_ID('dbo.AdhocBatch') IS NULL
CREATE TABLE dbo.AdhocBatch (
    BatchId    INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_AdhocBatch PRIMARY KEY,
    BatchNo    VARCHAR(20)   NOT NULL CONSTRAINT UQ_AdhocBatch_No UNIQUE,
    FeeHeadId  INT           NOT NULL CONSTRAINT FK_AdhocBatch_Head REFERENCES dbo.FeeHead(FeeHeadId),
    ClassLabel NVARCHAR(60)  NOT NULL,
    FeeYear    INT           NOT NULL,
    FeeMonth   TINYINT       NOT NULL,
    Remarks    NVARCHAR(150) NULL,
    FileName   NVARCHAR(150) NOT NULL,
    RowCnt     INT           NOT NULL,
    Total      DECIMAL(12,2) NOT NULL,
    CreatedBy  NVARCHAR(100) NOT NULL,
    CreatedAt  DATETIME2(0)  NOT NULL CONSTRAINT DF_AdhocBatch_CreatedAt DEFAULT SYSDATETIME()
);
GO
IF COL_LENGTH('dbo.StudentFee', 'BatchId') IS NULL
    ALTER TABLE dbo.StudentFee ADD BatchId INT NULL CONSTRAINT FK_StudentFee_Batch REFERENCES dbo.AdhocBatch(BatchId);
GO
IF TYPE_ID('dbo.AdhocLineList') IS NULL
    CREATE TYPE dbo.AdhocLineList AS TABLE (StudentId VARCHAR(10) NOT NULL PRIMARY KEY, Amount DECIMAL(12,2) NOT NULL, Particulars NVARCHAR(150) NULL);
GO

/* ---------- special payments to staff (coaching allowance, overtime, exam script checking …) ---------- */
IF OBJECT_ID('dbo.SpecialPayHead') IS NULL
CREATE TABLE dbo.SpecialPayHead (
    HeadId      INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_SpecialPayHead PRIMARY KEY,
    Name        NVARCHAR(60)  NOT NULL CONSTRAINT UQ_SpecialPayHead_Name UNIQUE,
    Description NVARCHAR(200) NULL,
    IsActive    BIT           NOT NULL CONSTRAINT DF_SpecialPayHead_IsActive DEFAULT 1,
    SortOrder   INT           NOT NULL CONSTRAINT DF_SpecialPayHead_Sort DEFAULT 0
);
GO
IF OBJECT_ID('dbo.SpecialPayment') IS NULL
CREATE TABLE dbo.SpecialPayment (
    SpecialPaymentId INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_SpecialPayment PRIMARY KEY,
    VoucherNo  VARCHAR(20)   NOT NULL CONSTRAINT UQ_SpecialPayment_No UNIQUE,
    StaffId    VARCHAR(10)   NOT NULL CONSTRAINT FK_SpecialPayment_Staff REFERENCES dbo.Staff(StaffId),
    HeadId     INT           NOT NULL CONSTRAINT FK_SpecialPayment_Head REFERENCES dbo.SpecialPayHead(HeadId),
    Amount     DECIMAL(12,2) NOT NULL CONSTRAINT CK_SpecialPayment_Amount CHECK (Amount > 0),
    ForYear    INT           NULL,
    ForMonth   TINYINT       NULL,
    Remarks    NVARCHAR(150) NULL,
    PayDate    DATE          NOT NULL,
    Channel    NVARCHAR(20)  NOT NULL,
    Reference  NVARCHAR(50)  NULL,
    ExpenseId  VARCHAR(20)   NULL CONSTRAINT FK_SpecialPayment_Expense REFERENCES dbo.Expense(ExpenseId),
    PaidBy     NVARCHAR(100) NOT NULL,
    CreatedAt  DATETIME2(0)  NOT NULL CONSTRAINT DF_SpecialPayment_CreatedAt DEFAULT SYSDATETIME(),
    IsVoid     BIT           NOT NULL CONSTRAINT DF_SpecialPayment_IsVoid DEFAULT 0,
    VoidReason NVARCHAR(200) NULL,
    VoidBy     NVARCHAR(100) NULL,
    VoidAt     DATETIME2(0)  NULL
);
GO
IF TYPE_ID('dbo.SpecialPayList') IS NULL
    CREATE TYPE dbo.SpecialPayList AS TABLE (StaffId VARCHAR(10) NOT NULL PRIMARY KEY, Amount DECIMAL(12,2) NOT NULL, Remarks NVARCHAR(150) NULL);
GO

/* ---------- class teachers: one per class-section, a teacher may lead several ---------- */
IF OBJECT_ID('dbo.ClassTeacher') IS NULL
BEGIN
    CREATE TABLE dbo.ClassTeacher (
        ClassId INT         NOT NULL CONSTRAINT FK_ClassTeacher_Class REFERENCES dbo.Class(ClassId),
        Section CHAR(1)     NOT NULL,
        StaffId VARCHAR(10) NOT NULL CONSTRAINT FK_ClassTeacher_Staff REFERENCES dbo.Staff(StaffId),
        CONSTRAINT PK_ClassTeacher PRIMARY KEY (ClassId, Section)
    );
    /* move the old one-class-per-teacher columns of Staff into the new table */
    EXEC (N'INSERT dbo.ClassTeacher (ClassId, Section, StaffId)
            SELECT ClassTeacherClassId, ClassTeacherSection, MIN(StaffId) FROM dbo.Staff
            WHERE ClassTeacherClassId IS NOT NULL AND ClassTeacherSection IS NOT NULL
            GROUP BY ClassTeacherClassId, ClassTeacherSection;
          UPDATE dbo.Staff SET ClassTeacherClassId = NULL, ClassTeacherSection = NULL;');
END
GO

/* ---------- class routine: school periods + one slot per class-section, day and period ---------- */
IF OBJECT_ID('dbo.RoutinePeriod') IS NULL
CREATE TABLE dbo.RoutinePeriod (
    PeriodId  INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_RoutinePeriod PRIMARY KEY,
    Label     NVARCHAR(30) NOT NULL,
    StartTime TIME(0)      NOT NULL,
    EndTime   TIME(0)      NOT NULL,
    IsBreak   BIT          NOT NULL CONSTRAINT DF_RoutinePeriod_IsBreak DEFAULT 0,
    CONSTRAINT CK_RoutinePeriod_Time CHECK (EndTime > StartTime)
);
GO
IF OBJECT_ID('dbo.RoutineSlot') IS NULL
CREATE TABLE dbo.RoutineSlot (
    ClassId        INT          NOT NULL CONSTRAINT FK_RoutineSlot_Class REFERENCES dbo.Class(ClassId),
    Section        CHAR(1)      NOT NULL,
    DayNo          TINYINT      NOT NULL CONSTRAINT CK_RoutineSlot_Day CHECK (DayNo BETWEEN 0 AND 6),   -- 0 = Sunday … 6 = Saturday
    PeriodId       INT          NOT NULL CONSTRAINT FK_RoutineSlot_Period REFERENCES dbo.RoutinePeriod(PeriodId) ON DELETE CASCADE,
    SubjectId      INT          NULL CONSTRAINT FK_RoutineSlot_Subject REFERENCES dbo.Subject(SubjectId),
    TeacherStaffId VARCHAR(10)  NULL CONSTRAINT FK_RoutineSlot_Staff REFERENCES dbo.Staff(StaffId),
    Room           NVARCHAR(20) NULL,
    CONSTRAINT PK_RoutineSlot PRIMARY KEY (ClassId, Section, DayNo, PeriodId)
);
GO
IF TYPE_ID('dbo.RoutineSlotList') IS NULL
    CREATE TYPE dbo.RoutineSlotList AS TABLE (DayNo TINYINT NOT NULL, PeriodId INT NOT NULL, SubjectId INT NULL, TeacherStaffId VARCHAR(10) NULL, Room NVARCHAR(20) NULL,
                                              PRIMARY KEY (DayNo, PeriodId));
GO

/* ---------- notice board (exam routine, holidays, events …) ---------- */
IF OBJECT_ID('dbo.Notice') IS NULL
CREATE TABLE dbo.Notice (
    NoticeId       INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Notice PRIMARY KEY,
    Title          NVARCHAR(150) NOT NULL,
    Body           NVARCHAR(MAX) NULL,
    Category       NVARCHAR(20)  NOT NULL CONSTRAINT DF_Notice_Category DEFAULT N'General',
    Audience       NVARCHAR(10)  NOT NULL CONSTRAINT CK_Notice_Audience CHECK (Audience IN ('All','Students','Staff')),
    PublishDate    DATE          NOT NULL,
    ExpiryDate     DATE          NULL,
    IsPinned       BIT           NOT NULL CONSTRAINT DF_Notice_IsPinned DEFAULT 0,
    AttachmentPath NVARCHAR(200) NULL,
    AttachmentName NVARCHAR(150) NULL,
    CreatedBy      NVARCHAR(100) NOT NULL,
    CreatedAt      DATETIME2(0)  NOT NULL CONSTRAINT DF_Notice_CreatedAt DEFAULT SYSDATETIME(),
    UpdatedAt      DATETIME2(0)  NULL
);
GO
IF OBJECT_ID('dbo.NoticeClass') IS NULL
CREATE TABLE dbo.NoticeClass (
    NoticeId INT NOT NULL CONSTRAINT FK_NoticeClass_Notice REFERENCES dbo.Notice(NoticeId) ON DELETE CASCADE,
    ClassId  INT NOT NULL CONSTRAINT FK_NoticeClass_Class REFERENCES dbo.Class(ClassId),
    CONSTRAINT PK_NoticeClass PRIMARY KEY (NoticeId, ClassId)
);
GO
IF OBJECT_ID('dbo.NoticeExamRow') IS NULL
CREATE TABLE dbo.NoticeExamRow (
    NoticeId  INT           NOT NULL CONSTRAINT FK_NoticeExamRow_Notice REFERENCES dbo.Notice(NoticeId) ON DELETE CASCADE,
    RowNo     INT           NOT NULL,
    ExamDate  DATE          NOT NULL,
    StartTime TIME(0)       NULL,
    EndTime   TIME(0)       NULL,
    Subject   NVARCHAR(100) NOT NULL,
    CONSTRAINT PK_NoticeExamRow PRIMARY KEY (NoticeId, RowNo)
);
GO
IF TYPE_ID('dbo.NoticeExamList') IS NULL
    CREATE TYPE dbo.NoticeExamList AS TABLE (RowNo INT NOT NULL PRIMARY KEY, ExamDate DATE NOT NULL, StartTime TIME(0) NULL, EndTime TIME(0) NULL, Subject NVARCHAR(100) NOT NULL);
GO

/* ---------- shifts (Morning / Day …): a school runs one or more; class-section groups, class teachers and routines are per shift ---------- */
IF OBJECT_ID('dbo.Shift') IS NULL
BEGIN
    CREATE TABLE dbo.Shift (
        ShiftId   INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Shift PRIMARY KEY,
        Name      NVARCHAR(20) NOT NULL CONSTRAINT UQ_Shift_Name UNIQUE,
        IsActive  BIT          NOT NULL CONSTRAINT DF_Shift_IsActive DEFAULT 1,
        SortOrder INT          NOT NULL CONSTRAINT DF_Shift_Sort DEFAULT 0
    );
    EXEC (N'INSERT dbo.Shift (Name, IsActive, SortOrder) VALUES (N''Morning'', 1, 1), (N''Day'', 1, 2);');
END
GO
/* school days of the week (0 = Sunday … 6 = Saturday); the rest are weekends */
IF COL_LENGTH('dbo.School', 'SchoolDays') IS NULL
    ALTER TABLE dbo.School ADD SchoolDays VARCHAR(20) NOT NULL CONSTRAINT DF_School_SchoolDays DEFAULT '0,1,2,3,4';
GO
IF COL_LENGTH('dbo.Student', 'ShiftId') IS NULL
    ALTER TABLE dbo.Student ADD ShiftId INT NOT NULL CONSTRAINT DF_Student_Shift DEFAULT 1 CONSTRAINT FK_Student_Shift REFERENCES dbo.Shift(ShiftId);
GO
IF COL_LENGTH('dbo.RoutinePeriod', 'ShiftId') IS NULL
    ALTER TABLE dbo.RoutinePeriod ADD ShiftId INT NOT NULL CONSTRAINT DF_RoutinePeriod_Shift DEFAULT 1 CONSTRAINT FK_RoutinePeriod_Shift REFERENCES dbo.Shift(ShiftId);
GO
IF COL_LENGTH('dbo.ClassTeacher', 'ShiftId') IS NULL
BEGIN
    ALTER TABLE dbo.ClassTeacher ADD ShiftId INT NOT NULL CONSTRAINT DF_ClassTeacher_Shift DEFAULT 1 CONSTRAINT FK_ClassTeacher_Shift REFERENCES dbo.Shift(ShiftId);
    EXEC (N'ALTER TABLE dbo.ClassTeacher DROP CONSTRAINT PK_ClassTeacher;
            ALTER TABLE dbo.ClassTeacher ADD CONSTRAINT PK_ClassTeacher PRIMARY KEY (ClassId, Section, ShiftId);');
END
GO

/* ---------- sections: names set by the admin (A, B, C … or Joba, Dolon Chapa …); used by every class ---------- */
IF OBJECT_ID('dbo.Section') IS NULL
BEGIN
    CREATE TABLE dbo.Section (
        SectionId INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Section PRIMARY KEY,
        Name      NVARCHAR(30) NOT NULL CONSTRAINT UQ_Section_Name UNIQUE,
        SortOrder INT          NOT NULL CONSTRAINT DF_Section_Sort DEFAULT 0,
        IsActive  BIT          NOT NULL CONSTRAINT DF_Section_IsActive DEFAULT 1
    );
    EXEC (N'INSERT dbo.Section (Name, SortOrder) VALUES (N''A'', 1), (N''B'', 2);');
END
GO
/* section columns were CHAR(1) (A / B only): widen them to hold any section name */
IF (SELECT max_length FROM sys.columns WHERE object_id = OBJECT_ID('dbo.Student') AND name = 'Section') = 1
BEGIN
    EXEC (N'DROP INDEX IX_Student_Class ON dbo.Student;
            DROP INDEX IX_StudentAtt_Class ON dbo.StudentAttendance;
            ALTER TABLE dbo.ClassTeacher DROP CONSTRAINT PK_ClassTeacher;
            ALTER TABLE dbo.RoutineSlot DROP CONSTRAINT PK_RoutineSlot;');
    EXEC (N'ALTER TABLE dbo.Student ALTER COLUMN Section NVARCHAR(30) NOT NULL;
            ALTER TABLE dbo.StudentHistory ALTER COLUMN Section NVARCHAR(30) NOT NULL;
            ALTER TABLE dbo.StudentAttendance ALTER COLUMN Section NVARCHAR(30) NOT NULL;
            ALTER TABLE dbo.ClassTeacher ALTER COLUMN Section NVARCHAR(30) NOT NULL;
            ALTER TABLE dbo.RoutineSlot ALTER COLUMN Section NVARCHAR(30) NOT NULL;');
    EXEC (N'CREATE INDEX IX_Student_Class ON dbo.Student(ClassId, Section, Roll);
            CREATE INDEX IX_StudentAtt_Class ON dbo.StudentAttendance(ClassId, Section, AttDate);
            ALTER TABLE dbo.ClassTeacher ADD CONSTRAINT PK_ClassTeacher PRIMARY KEY (ClassId, Section, ShiftId);
            ALTER TABLE dbo.RoutineSlot ADD CONSTRAINT PK_RoutineSlot PRIMARY KEY (ClassId, Section, DayNo, PeriodId);');
END
GO

/* ---------- per-user menu access (NULL = every menu the role allows) ---------- */
IF COL_LENGTH('dbo.AppUser', 'MenuAccess') IS NULL
    ALTER TABLE dbo.AppUser ADD MenuAccess VARCHAR(1000) NULL;
GO

/* ---------- school logo uploaded in Settings (NULL = the built-in logo) ---------- */
IF COL_LENGTH('dbo.School', 'LogoPath') IS NULL
    ALTER TABLE dbo.School ADD LogoPath NVARCHAR(200) NULL;
GO

/* ---------- admin-managed lists: waiver reasons and notice categories ---------- */
IF OBJECT_ID('dbo.LookupItem') IS NULL
CREATE TABLE dbo.LookupItem (
    ItemId    INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_LookupItem PRIMARY KEY,
    Kind      VARCHAR(20)   NOT NULL CONSTRAINT CK_LookupItem_Kind CHECK (Kind IN ('WaiverReason','NoticeCategory','Designation')),
    Name      NVARCHAR(60)  NOT NULL,
    SortOrder INT           NOT NULL CONSTRAINT DF_LookupItem_Sort DEFAULT 0,
    IsSystem  BIT           NOT NULL CONSTRAINT DF_LookupItem_System DEFAULT 0,   -- used by the app itself; cannot be removed or renamed
    CONSTRAINT UQ_LookupItem UNIQUE (Kind, Name)
);
GO
IF NOT EXISTS (SELECT 1 FROM dbo.LookupItem WHERE Kind = 'WaiverReason')
    INSERT dbo.LookupItem (Kind, Name, SortOrder, IsSystem) VALUES
    ('WaiverReason', N'Financial hardship', 1, 0), ('WaiverReason', N'Sibling concession', 2, 0), ('WaiverReason', N'Merit / Scholarship', 3, 0),
    ('WaiverReason', N'Staff concession', 4, 0), ('WaiverReason', N'Management decision', 5, 0), ('WaiverReason', N'Late admission', 6, 0),
    ('WaiverReason', N'Other', 99, 1);
IF NOT EXISTS (SELECT 1 FROM dbo.LookupItem WHERE Kind = 'NoticeCategory')
    INSERT dbo.LookupItem (Kind, Name, SortOrder, IsSystem) VALUES
    ('NoticeCategory', N'General', 1, 1), ('NoticeCategory', N'Exam Routine', 2, 1), ('NoticeCategory', N'Exam', 3, 0), ('NoticeCategory', N'Holiday', 4, 0),
    ('NoticeCategory', N'Event', 5, 0), ('NoticeCategory', N'Fees', 6, 0), ('NoticeCategory', N'Admission', 7, 0);
GO
/* staff designations are an admin-managed list too; Principal, Assistant Principal and Teacher are built in (teaching roles) */
IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_LookupItem_Kind' AND definition NOT LIKE '%Designation%')
BEGIN
    ALTER TABLE dbo.LookupItem DROP CONSTRAINT CK_LookupItem_Kind;
    ALTER TABLE dbo.LookupItem ADD CONSTRAINT CK_LookupItem_Kind CHECK (Kind IN ('WaiverReason','NoticeCategory','Designation'));
END
GO
IF NOT EXISTS (SELECT 1 FROM dbo.LookupItem WHERE Kind = 'Designation')
BEGIN
    INSERT dbo.LookupItem (Kind, Name, SortOrder, IsSystem) VALUES
    ('Designation', N'Principal', 1, 1), ('Designation', N'Assistant Principal', 2, 1), ('Designation', N'Teacher', 3, 1), ('Designation', N'Accountant', 4, 0),
    ('Designation', N'Manager', 5, 0), ('Designation', N'Peon', 6, 0), ('Designation', N'Guard', 7, 0), ('Designation', N'Other', 8, 0);
    /* keep any designation already given to a staff member */
    INSERT dbo.LookupItem (Kind, Name, SortOrder, IsSystem)
    SELECT 'Designation', d.Designation, 8 + ROW_NUMBER() OVER (ORDER BY d.Designation), 0
    FROM (SELECT DISTINCT Designation FROM dbo.Staff) d
    WHERE NOT EXISTS (SELECT 1 FROM dbo.LookupItem l WHERE l.Kind = 'Designation' AND l.Name = d.Designation);
END
GO

/* ---------- periodic components: an amount per charge month (used when no class / category rule is set) ---------- */
IF COL_LENGTH('dbo.FeeHeadMonth', 'Amount') IS NULL
    ALTER TABLE dbo.FeeHeadMonth ADD Amount DECIMAL(12,2) NULL;
GO
IF TYPE_ID('dbo.MonthAmountList') IS NULL
    CREATE TYPE dbo.MonthAmountList AS TABLE (Mo TINYINT NOT NULL PRIMARY KEY, Amount DECIMAL(12,2) NULL);
GO

/* ---------- attendance speed: active-student lookups and 30-day absence counts ---------- */
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_Student_Session')
    CREATE INDEX IX_Student_Session ON dbo.Student(SessionYear, Status) INCLUDE (ClassId, Section, ShiftId, Roll, Name, AdmissionDate);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_StudentAtt_Student')
    CREATE INDEX IX_StudentAtt_Student ON dbo.StudentAttendance(StudentId, AttDate) INCLUDE (Status);
GO

/* ---------- leave management: leave types (yearly allowance) and requests ---------- */
IF OBJECT_ID('dbo.LeaveType') IS NULL
CREATE TABLE dbo.LeaveType (
    LeaveTypeId INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_LeaveType PRIMARY KEY,
    Name        NVARCHAR(40) NOT NULL CONSTRAINT UQ_LeaveType_Name UNIQUE,
    DaysPerYear INT          NOT NULL CONSTRAINT DF_LeaveType_Days DEFAULT 0,      -- 0 = no limit
    IsPaid      BIT          NOT NULL CONSTRAINT DF_LeaveType_Paid DEFAULT 1,
    IsActive    BIT          NOT NULL CONSTRAINT DF_LeaveType_Active DEFAULT 1,
    SortOrder   INT          NOT NULL CONSTRAINT DF_LeaveType_Sort DEFAULT 0
);
GO
IF NOT EXISTS (SELECT 1 FROM dbo.LeaveType)
    INSERT dbo.LeaveType (Name, DaysPerYear, IsPaid, SortOrder) VALUES
    (N'Casual Leave', 10, 1, 1), (N'Sick Leave', 14, 1, 2), (N'Earned Leave', 20, 1, 3), (N'Maternity Leave', 112, 1, 4), (N'Leave Without Pay', 0, 0, 5);
GO
IF OBJECT_ID('dbo.LeaveRequest') IS NULL
CREATE TABLE dbo.LeaveRequest (
    LeaveId     INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_LeaveRequest PRIMARY KEY,
    StaffId     VARCHAR(10)   NOT NULL CONSTRAINT FK_Leave_Staff REFERENCES dbo.Staff(StaffId),
    LeaveTypeId INT           NOT NULL CONSTRAINT FK_Leave_Type REFERENCES dbo.LeaveType(LeaveTypeId),
    FromDate    DATE          NOT NULL,
    ToDate      DATE          NOT NULL,
    Days        INT           NOT NULL,                       -- school days in the range (weekends and holidays not counted)
    Reason      NVARCHAR(500) NOT NULL,
    Status      VARCHAR(10)   NOT NULL CONSTRAINT DF_Leave_Status DEFAULT 'Pending'
                CONSTRAINT CK_Leave_Status CHECK (Status IN ('Pending','Approved','Rejected','Cancelled')),
    IsSelf      BIT           NOT NULL CONSTRAINT DF_Leave_Self DEFAULT 0,   -- applied by the staff member from their own login
    AppliedBy   NVARCHAR(100) NOT NULL,
    AppliedAt   DATETIME2(0)  NOT NULL CONSTRAINT DF_Leave_AppliedAt DEFAULT SYSDATETIME(),
    ActionBy    NVARCHAR(100) NULL,
    ActionAt    DATETIME2(0)  NULL,
    ActionNote  NVARCHAR(300) NULL,
    CONSTRAINT CK_Leave_Range CHECK (ToDate >= FromDate)
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_Leave_Staff')
    CREATE INDEX IX_Leave_Staff ON dbo.LeaveRequest(StaffId, FromDate) INCLUDE (Status, ToDate, LeaveTypeId, Days);
GO

/* ---------- staff profile: photo, remarks (teacher / principal) and education ---------- */
IF COL_LENGTH('dbo.Staff', 'PhotoPath') IS NULL ALTER TABLE dbo.Staff ADD PhotoPath NVARCHAR(200) NULL;
IF COL_LENGTH('dbo.Staff', 'Remarks') IS NULL ALTER TABLE dbo.Staff ADD Remarks NVARCHAR(500) NULL;
GO
IF OBJECT_ID('dbo.StaffEducation') IS NULL
CREATE TABLE dbo.StaffEducation (
    EducationId INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_StaffEducation PRIMARY KEY,
    StaffId     VARCHAR(10)   NOT NULL CONSTRAINT FK_StaffEdu_Staff REFERENCES dbo.Staff(StaffId),
    Degree      NVARCHAR(80)  NOT NULL,          -- exam / degree, e.g. SSC, HSC, BSc, MA, B.Ed
    Institute   NVARCHAR(150) NULL,
    Board       NVARCHAR(100) NULL,              -- board / university
    PassYear    SMALLINT      NULL,
    Result      NVARCHAR(30)  NULL,              -- GPA / CGPA / class
    SortOrder   INT           NOT NULL CONSTRAINT DF_StaffEdu_Sort DEFAULT 0
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_StaffEdu_Staff') CREATE INDEX IX_StaffEdu_Staff ON dbo.StaffEducation(StaffId, SortOrder);
GO
