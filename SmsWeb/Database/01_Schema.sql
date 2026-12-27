/* =========================================================================
   Olympious SMS – database schema (SQL Server / LocalDB)
   Run order: 01_Schema.sql → 02_Procedures.sql → 03_Seed.sql
   The web app runs these automatically when the database does not exist.
   ========================================================================= */
SET NOCOUNT ON;
GO

CREATE TABLE dbo.School (
    SchoolId    INT           NOT NULL CONSTRAINT PK_School PRIMARY KEY,
    Name        NVARCHAR(150) NOT NULL,
    ShortName   NVARCHAR(20)  NOT NULL,
    Address     NVARCHAR(250) NOT NULL,
    Phone       NVARCHAR(50)  NULL,
    Email       NVARCHAR(100) NULL,
    EIIN        NVARCHAR(20)  NULL,
    CurrentYear INT           NOT NULL,
    ReceiptFooter NVARCHAR(250) NULL
);

CREATE TABLE dbo.Class (
    ClassId   INT          NOT NULL CONSTRAINT PK_Class PRIMARY KEY,
    Name      NVARCHAR(30) NOT NULL CONSTRAINT UQ_Class_Name UNIQUE,
    SortOrder INT          NOT NULL
);

CREATE TABLE dbo.Staff (
    StaffId      VARCHAR(10)   NOT NULL CONSTRAINT PK_Staff PRIMARY KEY,
    Name         NVARCHAR(100) NOT NULL,
    Designation  NVARCHAR(40)  NOT NULL,
    Gender       NVARCHAR(10)  NULL,
    Phone        NVARCHAR(30)  NULL,
    Email        NVARCHAR(100) NULL,
    Subject      NVARCHAR(50)  NULL,
    JoinDate     DATE          NULL,
    Salary       DECIMAL(12,2) NOT NULL CONSTRAINT DF_Staff_Salary DEFAULT 0,
    ClassTeacherClassId INT    NULL CONSTRAINT FK_Staff_Class REFERENCES dbo.Class(ClassId),
    ClassTeacherSection CHAR(1) NULL,
    Status       NVARCHAR(10)  NOT NULL CONSTRAINT DF_Staff_Status DEFAULT 'Active'
);

CREATE TABLE dbo.AppUser (
    UserId       INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_AppUser PRIMARY KEY,
    Username     NVARCHAR(50)  NOT NULL CONSTRAINT UQ_AppUser_Username UNIQUE,
    FullName     NVARCHAR(100) NOT NULL,
    Role         NVARCHAR(20)  NOT NULL CONSTRAINT CK_AppUser_Role CHECK (Role IN ('Admin','Manager','Accountant','Teacher')),
    StaffId      VARCHAR(10)   NULL CONSTRAINT FK_AppUser_Staff REFERENCES dbo.Staff(StaffId),
    PasswordSalt NVARCHAR(36)  NOT NULL,
    PasswordHash VARBINARY(32) NOT NULL,
    IsActive     BIT           NOT NULL CONSTRAINT DF_AppUser_IsActive DEFAULT 1,
    LastLoginAt  DATETIME2(0)  NULL,
    CreatedAt    DATETIME2(0)  NOT NULL CONSTRAINT DF_AppUser_CreatedAt DEFAULT SYSDATETIME()
);

CREATE TABLE dbo.Student (
    StudentId     VARCHAR(10)   NOT NULL CONSTRAINT PK_Student PRIMARY KEY,
    Name          NVARCHAR(100) NOT NULL,
    Gender        NVARCHAR(10)  NOT NULL,
    DateOfBirth   DATE          NULL,
    BloodGroup    NVARCHAR(5)   NULL,
    ClassId       INT           NOT NULL CONSTRAINT FK_Student_Class REFERENCES dbo.Class(ClassId),
    Section       CHAR(1)       NOT NULL,
    Roll          INT           NOT NULL,
    Guardian      NVARCHAR(100) NULL,
    Relation      NVARCHAR(20)  NULL,
    Phone         NVARCHAR(30)  NULL,
    Email         NVARCHAR(100) NULL,
    Address       NVARCHAR(250) NULL,
    AdmissionDate DATE          NOT NULL,
    SessionYear   INT           NOT NULL,
    Status        NVARCHAR(10)  NOT NULL CONSTRAINT DF_Student_Status DEFAULT 'Active'
                  CONSTRAINT CK_Student_Status CHECK (Status IN ('Active','Inactive')),
    InactiveReason NVARCHAR(100) NULL,
    PasswordSalt  NVARCHAR(36)  NOT NULL,
    PasswordHash  VARBINARY(32) NOT NULL,
    CreatedAt     DATETIME2(0)  NOT NULL CONSTRAINT DF_Student_CreatedAt DEFAULT SYSDATETIME()
);
CREATE INDEX IX_Student_Class ON dbo.Student(ClassId, Section, Roll);

/* ---------- fees ---------- */
CREATE TABLE dbo.FeeHead (
    FeeHeadId INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_FeeHead PRIMARY KEY,
    Name      NVARCHAR(60) NOT NULL CONSTRAINT UQ_FeeHead_Name UNIQUE,
    FeeType   NVARCHAR(10) NOT NULL CONSTRAINT CK_FeeHead_Type CHECK (FeeType IN ('Monthly','OneTime','Periodic','Adhoc')),
    IsActive  BIT          NOT NULL CONSTRAINT DF_FeeHead_IsActive DEFAULT 1,
    SortOrder INT          NOT NULL CONSTRAINT DF_FeeHead_Sort DEFAULT 0
);

/* Class-wise amount of a fee head. Month is NULL for Monthly / OneTime heads; 1–12 for Periodic heads. */
CREATE TABLE dbo.ClassFee (
    ClassFeeId INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_ClassFee PRIMARY KEY,
    ClassId    INT           NOT NULL CONSTRAINT FK_ClassFee_Class REFERENCES dbo.Class(ClassId),
    FeeHeadId  INT           NOT NULL CONSTRAINT FK_ClassFee_Head REFERENCES dbo.FeeHead(FeeHeadId),
    FeeMonth   TINYINT       NULL,
    Amount     DECIMAL(12,2) NOT NULL
);
CREATE UNIQUE INDEX UX_ClassFee ON dbo.ClassFee(ClassId, FeeHeadId, FeeMonth);

/* Charges posted to a student (generated from ClassFee, or adhoc). */
CREATE TABLE dbo.StudentFee (
    StudentFeeId INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_StudentFee PRIMARY KEY,
    StudentId    VARCHAR(10)   NOT NULL CONSTRAINT FK_StudentFee_Student REFERENCES dbo.Student(StudentId),
    FeeHeadId    INT           NOT NULL CONSTRAINT FK_StudentFee_Head REFERENCES dbo.FeeHead(FeeHeadId),
    FeeYear      INT           NOT NULL,
    FeeMonth     TINYINT       NULL,
    Amount       DECIMAL(12,2) NOT NULL,
    Particulars  NVARCHAR(150) NULL,
    CreatedAt    DATETIME2(0)  NOT NULL CONSTRAINT DF_StudentFee_CreatedAt DEFAULT SYSDATETIME()
);
CREATE INDEX IX_StudentFee_Student ON dbo.StudentFee(StudentId, FeeYear, FeeMonth);

CREATE TABLE dbo.Receipt (
    ReceiptNo    VARCHAR(20)   NOT NULL CONSTRAINT PK_Receipt PRIMARY KEY,
    StudentId    VARCHAR(10)   NOT NULL CONSTRAINT FK_Receipt_Student REFERENCES dbo.Student(StudentId),
    ReceiptDate  DATETIME2(0)  NOT NULL,
    Channel      NVARCHAR(20)  NOT NULL,
    Reference    NVARCHAR(60)  NULL,
    SubTotal     DECIMAL(12,2) NOT NULL,
    Waiver       DECIMAL(12,2) NOT NULL CONSTRAINT DF_Receipt_Waiver DEFAULT 0,
    WaiverReason NVARCHAR(100) NULL,
    Fine         DECIMAL(12,2) NOT NULL CONSTRAINT DF_Receipt_Fine DEFAULT 0,
    Total        DECIMAL(12,2) NOT NULL,
    Remarks      NVARCHAR(200) NULL,
    CreatedBy    NVARCHAR(100) NOT NULL,
    IsVoid       BIT           NOT NULL CONSTRAINT DF_Receipt_IsVoid DEFAULT 0,
    VoidReason   NVARCHAR(200) NULL,
    VoidBy       NVARCHAR(100) NULL,
    VoidAt       DATETIME2(0)  NULL
);
CREATE INDEX IX_Receipt_Student ON dbo.Receipt(StudentId);
CREATE INDEX IX_Receipt_Date ON dbo.Receipt(ReceiptDate);

CREATE TABLE dbo.ReceiptItem (
    ReceiptItemId INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_ReceiptItem PRIMARY KEY,
    ReceiptNo     VARCHAR(20)   NOT NULL CONSTRAINT FK_ReceiptItem_Receipt REFERENCES dbo.Receipt(ReceiptNo),
    StudentFeeId  INT           NOT NULL CONSTRAINT FK_ReceiptItem_Fee REFERENCES dbo.StudentFee(StudentFeeId),
    Amount        DECIMAL(12,2) NOT NULL
);
CREATE INDEX IX_ReceiptItem_Fee ON dbo.ReceiptItem(StudentFeeId);

/* ---------- exams ---------- */
CREATE TABLE dbo.Subject (
    SubjectId INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Subject PRIMARY KEY,
    ClassId   INT          NOT NULL CONSTRAINT FK_Subject_Class REFERENCES dbo.Class(ClassId),
    Code      VARCHAR(10)  NOT NULL,
    Name      NVARCHAR(60) NOT NULL,
    SortOrder INT          NOT NULL CONSTRAINT DF_Subject_Sort DEFAULT 0,
    TeacherStaffId VARCHAR(10) NULL CONSTRAINT FK_Subject_Staff REFERENCES dbo.Staff(StaffId),
    IsActive  BIT          NOT NULL CONSTRAINT DF_Subject_IsActive DEFAULT 1
);
CREATE UNIQUE INDEX UX_Subject_ClassCode ON dbo.Subject(ClassId, Code);

CREATE TABLE dbo.ExamTerm (
    TermId      INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_ExamTerm PRIMARY KEY,
    Name        NVARCHAR(60) NOT NULL,
    ExamYear    INT          NOT NULL,
    ExamDate    DATE         NULL,
    IsOpen      BIT          NOT NULL CONSTRAINT DF_ExamTerm_IsOpen DEFAULT 1,
    IsPublished BIT          NOT NULL CONSTRAINT DF_ExamTerm_IsPublished DEFAULT 0,
    SortOrder   INT          NOT NULL CONSTRAINT DF_ExamTerm_Sort DEFAULT 0
);

CREATE TABLE dbo.FullMark (
    TermId    INT NOT NULL CONSTRAINT FK_FullMark_Term REFERENCES dbo.ExamTerm(TermId),
    SubjectId INT NOT NULL CONSTRAINT FK_FullMark_Subject REFERENCES dbo.Subject(SubjectId),
    FullMarks DECIMAL(6,2) NOT NULL,
    PassMarks DECIMAL(6,2) NOT NULL,
    CONSTRAINT PK_FullMark PRIMARY KEY (TermId, SubjectId)
);

CREATE TABLE dbo.Mark (
    TermId    INT          NOT NULL CONSTRAINT FK_Mark_Term REFERENCES dbo.ExamTerm(TermId),
    SubjectId INT          NOT NULL CONSTRAINT FK_Mark_Subject REFERENCES dbo.Subject(SubjectId),
    StudentId VARCHAR(10)  NOT NULL CONSTRAINT FK_Mark_Student REFERENCES dbo.Student(StudentId),
    Marks     DECIMAL(6,2) NULL,
    IsAbsent  BIT          NOT NULL CONSTRAINT DF_Mark_IsAbsent DEFAULT 0,
    EnteredBy NVARCHAR(100) NOT NULL,
    EnteredAt DATETIME2(0) NOT NULL CONSTRAINT DF_Mark_EnteredAt DEFAULT SYSDATETIME(),
    CONSTRAINT PK_Mark PRIMARY KEY (TermId, SubjectId, StudentId)
);
GO

/* Table type for bulk mark saving */
CREATE TYPE dbo.MarkList AS TABLE (
    StudentId VARCHAR(10)  NOT NULL PRIMARY KEY,
    Marks     DECIMAL(6,2) NULL,
    IsAbsent  BIT          NOT NULL
);
GO
CREATE TYPE dbo.IdList AS TABLE (Id INT NOT NULL PRIMARY KEY);
GO
