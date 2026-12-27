/* =========================================================================
   Olympious SMS – demo data. All passwords: 1
   ========================================================================= */
SET NOCOUNT ON;
GO

INSERT dbo.School (SchoolId, Name, ShortName, Address, Phone, Email, EIIN, CurrentYear, ReceiptFooter)
VALUES (1, N'Olympious High School', N'OHS', N'Purbo Lamapara, Fatullah, Narayanganj', N'+880 1711-000000', N'info@olympious.edu.bd', N'108234', 2026,
        N'Fees once paid are not refundable. Please preserve this receipt.');

INSERT dbo.Class (ClassId, Name, SortOrder) VALUES
 (1, N'Play', 1), (2, N'Nursery', 2), (3, N'KG', 3), (4, N'Class 1', 4), (5, N'Class 2', 5), (6, N'Class 3', 6), (7, N'Class 4', 7),
 (8, N'Class 5', 8), (9, N'Class 6', 9), (10, N'Class 7', 10), (11, N'Class 8', 11), (12, N'Class 9', 12), (13, N'Class 10', 13);

INSERT dbo.Staff (StaffId, Name, Designation, Gender, Phone, Email, Subject, JoinDate, Salary, ClassTeacherClassId, ClassTeacherSection) VALUES
 ('EMP-001', N'Rahima Akter',   N'Teacher',    N'Female', N'01720000001', N'rahima.akter@olympious.edu.bd',   N'Bangla',         '2019-01-05', 24000, 8, 'A'),
 ('EMP-002', N'Kamrul Hasan',   N'Teacher',    N'Male',   N'01720000002', N'kamrul.hasan@olympious.edu.bd',   N'Mathematics',    '2018-03-01', 27500, 13, 'A'),
 ('EMP-003', N'Shirin Sultana', N'Teacher',    N'Female', N'01720000003', N'shirin.sultana@olympious.edu.bd', N'English',        '2020-02-10', 24000, 6, 'A'),
 ('EMP-004', N'Mizanur Rahman', N'Teacher',    N'Male',   N'01720000004', N'mizanur.rahman@olympious.edu.bd', N'Science',        '2021-01-03', 25500, 10, 'B'),
 ('EMP-005', N'Farhana Yasmin', N'Teacher',    N'Female', N'01720000005', N'farhana.yasmin@olympious.edu.bd', N'Social Science', '2022-07-01', 22000, 4, 'A'),
 ('EMP-006', N'Tanvir Ahmed',   N'Teacher',    N'Male',   N'01720000006', N'tanvir.ahmed@olympious.edu.bd',   N'ICT',            '2023-01-08', 21000, 11, 'A'),
 ('EMP-007', N'Nasima Begum',   N'Teacher',    N'Female', N'01720000007', N'nasima.begum@olympious.edu.bd',   N'Religion',       '2017-01-02', 20000, 3, 'A'),
 ('EMP-008', N'Jahid Hossain',  N'Teacher',    N'Male',   N'01720000008', N'jahid.hossain@olympious.edu.bd',  N'Drawing',        '2024-02-01', 18500, NULL, NULL),
 ('EMP-009', N'Abdul Karim',    N'Accountant', N'Male',   N'01720000009', N'abdul.karim@olympious.edu.bd',    NULL,              '2016-05-01', 26000, NULL, NULL),
 ('EMP-010', N'Selina Parvin',  N'Manager',    N'Female', N'01720000010', N'selina.parvin@olympious.edu.bd',  NULL,              '2015-01-01', 38500, NULL, NULL),
 ('EMP-011', N'Md. Rafiq',      N'Peon',       N'Male',   N'01720000011', NULL,                               NULL,              '2018-06-01', 9000,  NULL, NULL),
 ('EMP-012', N'Hasina Khatun',  N'Peon',       N'Female', N'01720000012', NULL,                               NULL,              '2021-09-01', 8500,  NULL, NULL),
 ('EMP-013', N'Md. Alamgir',    N'Guard',      N'Male',   N'01720000013', NULL,                               NULL,              '2020-01-01', 10000, NULL, NULL);

/* users (password 1) */
DECLARE @u TABLE (Username NVARCHAR(50), FullName NVARCHAR(100), Role NVARCHAR(20), StaffId VARCHAR(10));
INSERT @u VALUES (N'admin', N'Admin User', N'Admin', NULL), (N'selina', N'Selina Parvin', N'Manager', 'EMP-010'), (N'karim', N'Abdul Karim', N'Accountant', 'EMP-009'),
                 (N'rahima', N'Rahima Akter', N'Teacher', 'EMP-001'), (N'kamrul', N'Kamrul Hasan', N'Teacher', 'EMP-002');
INSERT dbo.AppUser (Username, FullName, Role, StaffId, PasswordSalt, PasswordHash)
SELECT Username, FullName, Role, StaffId, x.Salt, dbo.fn_HashPassword(x.Salt, N'1')
FROM @u CROSS APPLY (SELECT CONVERT(NVARCHAR(36), NEWID()) AS Salt) x;

/* ---------- students: 10 per class (5 per section) ---------- */
DECLARE @fm TABLE (i INT IDENTITY(0,1), n NVARCHAR(20)); INSERT @fm (n) VALUES (N'Arif'),(N'Rahim'),(N'Tanvir'),(N'Sakib'),(N'Nafis'),(N'Imran'),(N'Fahim'),(N'Rafi'),(N'Siam'),(N'Mahin'),(N'Ayaan'),(N'Zayan'),(N'Rayhan'),(N'Tahmid'),(N'Shihab'),(N'Adnan'),(N'Farhan');
DECLARE @ff TABLE (i INT IDENTITY(0,1), n NVARCHAR(20)); INSERT @ff (n) VALUES (N'Ayesha'),(N'Nusrat'),(N'Tasnim'),(N'Fatema'),(N'Sadia'),(N'Maliha'),(N'Raisa'),(N'Anika'),(N'Lamia'),(N'Nabila'),(N'Sumaiya'),(N'Tahsin'),(N'Jannat'),(N'Samiha'),(N'Riya'),(N'Mehjabin');
DECLARE @ln TABLE (i INT IDENTITY(0,1), n NVARCHAR(20)); INSERT @ln (n) VALUES (N'Rahman'),(N'Hossain'),(N'Ahmed'),(N'Islam'),(N'Chowdhury'),(N'Khan'),(N'Uddin'),(N'Sarker'),(N'Mahmud'),(N'Haque'),(N'Kabir'),(N'Talukder'),(N'Siddique'),(N'Alam'),(N'Karim');
DECLARE @ar TABLE (i INT IDENTITY(0,1), n NVARCHAR(60)); INSERT @ar (n) VALUES (N'Fatullah, Narayanganj'),(N'Lamapara, Fatullah'),(N'Pagla, Narayanganj'),(N'Chashara, Narayanganj'),(N'Shibu Market, Fatullah'),(N'Kashipur, Narayanganj');

;WITH k AS (SELECT TOP 10 ROW_NUMBER() OVER (ORDER BY (SELECT 1)) AS k FROM sys.objects),
base AS (
    SELECT c.ClassId, c.SortOrder, k.k,
           CAST('2026' + RIGHT('0' + CAST(c.SortOrder AS VARCHAR(2)), 2) + RIGHT('0' + CAST(k.k AS VARCHAR(2)), 2) AS VARCHAR(10)) AS StudentId,
           ABS(CAST(SUBSTRING(HASHBYTES('MD5', CONCAT('stu', c.SortOrder, '-', k.k)), 1, 4) AS INT)) AS h
    FROM dbo.Class c CROSS JOIN k
)
INSERT dbo.Student (StudentId, Name, Gender, DateOfBirth, BloodGroup, ClassId, Section, Roll, Guardian, Relation, Phone, Email, Address, AdmissionDate, SessionYear, PasswordSalt, PasswordHash)
SELECT b.StudentId,
       CASE WHEN b.h % 2 = 0 THEN fm.n ELSE ff.n END + N' ' + ln.n,
       CASE WHEN b.h % 2 = 0 THEN N'Male' ELSE N'Female' END,
       DATEFROMPARTS(2026 - 4 - b.SortOrder, 1 + b.h % 12, 1 + b.h % 28),
       CHOOSE(1 + b.h % 6, 'A+', 'B+', 'O+', 'AB+', 'A-', 'O-'),
       b.ClassId, CASE WHEN b.k <= 5 THEN 'A' ELSE 'B' END, (b.k - 1) % 5 + 1,
       N'Md. ' + fg.n + N' ' + ln.n, N'Father',
       '01' + CHOOSE(1 + b.h % 6, '3', '5', '6', '7', '8', '9') + RIGHT('0000000' + CAST(b.h % 100000000 AS VARCHAR(10)), 8),
       LOWER(CASE WHEN b.h % 2 = 0 THEN fm.n ELSE ff.n END) + '.' + LOWER(ln.n) + CAST(b.k AS VARCHAR(2)) + '@mail.com',
       ar.n,
       CASE WHEN b.SortOrder = 1 OR b.h % 7 = 0 THEN '2026-01-0' + CAST(2 + b.h % 7 AS VARCHAR(1)) ELSE DATEFROMPARTS(2025 - (b.h % CASE WHEN b.SortOrder > 6 THEN 6 ELSE b.SortOrder END), 1, 5) END,
       2026, x.Salt, dbo.fn_HashPassword(x.Salt, N'1')
FROM base b
JOIN @fm fm ON fm.i = b.h % 17
JOIN @ff ff ON ff.i = (b.h / 3) % 16
JOIN @fm fg ON fg.i = (b.h / 7) % 17
JOIN @ln ln ON ln.i = (b.h / 11) % 15
JOIN @ar ar ON ar.i = (b.h / 13) % 6
CROSS APPLY (SELECT CONVERT(NVARCHAR(36), NEWID()) AS Salt) x;

/* ---------- fee heads & class-wise amounts ---------- */
SET IDENTITY_INSERT dbo.FeeHead ON;
INSERT dbo.FeeHead (FeeHeadId, Name, FeeType, SortOrder) VALUES
 (1, N'Tuition Fee', 'Monthly', 1), (2, N'Admission Fee', 'OneTime', 2), (3, N'Session Fee', 'Periodic', 3), (4, N'Exam Fee', 'Periodic', 4),
 (5, N'Library Fine', 'Adhoc', 5), (6, N'Other', 'Adhoc', 6);
SET IDENTITY_INSERT dbo.FeeHead OFF;

INSERT dbo.ClassFee (ClassId, FeeHeadId, FeeMonth, Amount)
SELECT ClassId, 1, NULL, 800 + SortOrder * 100 FROM dbo.Class
UNION ALL SELECT ClassId, 2, NULL, 3000 + SortOrder * 200 FROM dbo.Class
UNION ALL SELECT ClassId, 3, 1, 1500 + SortOrder * 100 FROM dbo.Class
UNION ALL SELECT c.ClassId, 4, m.m, 300 + c.SortOrder * 30 FROM dbo.Class c CROSS JOIN (VALUES (4), (8), (11)) m(m);

EXEC dbo.usp_Fee_EnsureAll;

/* ---------- payments: one receipt per paid month ---------- */
CREATE TABLE #pay (StudentId VARCHAR(10), Mo INT, ReceiptDate DATETIME2(0), Channel NVARCHAR(20), ReceiptNo VARCHAR(20));
;WITH s AS (
    SELECT StudentId, ABS(CHECKSUM(StudentId + 'pay')) % 100 AS v FROM dbo.Student
), p AS (
    SELECT StudentId, v, CASE WHEN v < 15 THEN 12 WHEN v < 40 THEN 11 WHEN v < 62 THEN 10 WHEN v < 75 THEN 9 WHEN v < 88 THEN 6 ELSE 2 END AS UpTo FROM s
), m AS (SELECT TOP 12 ROW_NUMBER() OVER (ORDER BY (SELECT 1)) AS Mo FROM sys.objects)
INSERT #pay (StudentId, Mo, ReceiptDate, Channel)
SELECT p.StudentId, m.Mo,
       CASE WHEN m.Mo = 12 THEN DATEADD(MINUTE, 540 + ABS(CHECKSUM(p.StudentId)) % 300, CAST(CAST(GETDATE() AS DATE) AS DATETIME2(0)))
            ELSE DATEADD(MINUTE, 540 + ABS(CHECKSUM(p.StudentId, m.Mo)) % 360, CAST(DATEFROMPARTS(2026, m.Mo, 1 + ABS(CHECKSUM(p.StudentId, m.Mo)) % 20) AS DATETIME2(0))) END,
       CHOOSE(1 + ABS(CAST(SUBSTRING(HASHBYTES('MD5', CONCAT(p.StudentId, m.Mo, 'ch')), 1, 4) AS INT)) % 10, N'Cash', N'Cash', N'Cash', N'Cash', N'Cash', N'Cash', N'bKash', N'bKash', N'Nagad', N'Bank')
FROM p JOIN m ON m.Mo <= p.UpTo;

;WITH n AS (SELECT ReceiptNo, ROW_NUMBER() OVER (ORDER BY ReceiptDate, StudentId) AS rn FROM #pay)
UPDATE n SET ReceiptNo = 'RCP-2026-' + RIGHT('00000' + CAST(rn AS VARCHAR(6)), 5);

INSERT dbo.Receipt (ReceiptNo, StudentId, ReceiptDate, Channel, Reference, SubTotal, Waiver, Fine, Total, CreatedBy)
SELECT p.ReceiptNo, p.StudentId, p.ReceiptDate, p.Channel,
       CASE WHEN p.Channel IN (N'bKash', N'Nagad') THEN 'TX' + RIGHT('00000000' + CAST(ABS(CHECKSUM(p.ReceiptNo)) % 100000000 AS VARCHAR(10)), 8) END,
       t.Amt, 0, 0, t.Amt, N'Abdul Karim'
FROM #pay p
CROSS APPLY (SELECT SUM(sf.Amount) AS Amt FROM dbo.StudentFee sf WHERE sf.StudentId = p.StudentId AND sf.FeeYear = 2026 AND sf.FeeMonth = p.Mo) t
WHERE t.Amt > 0;

INSERT dbo.ReceiptItem (ReceiptNo, StudentFeeId, Amount)
SELECT p.ReceiptNo, sf.StudentFeeId, sf.Amount
FROM #pay p JOIN dbo.StudentFee sf ON sf.StudentId = p.StudentId AND sf.FeeYear = 2026 AND sf.FeeMonth = p.Mo
WHERE EXISTS (SELECT 1 FROM dbo.Receipt r WHERE r.ReceiptNo = p.ReceiptNo);
DROP TABLE #pay;

/* a voided receipt for the demo (its month becomes due again) */
UPDATE TOP (1) dbo.Receipt SET IsVoid = 1, VoidReason = N'Entered by mistake', VoidBy = N'Admin User', VoidAt = DATEADD(HOUR, 2, ReceiptDate)
WHERE ReceiptNo = (SELECT MAX(ReceiptNo) FROM dbo.Receipt WHERE MONTH(ReceiptDate) = 11);

/* ---------- exams ---------- */
INSERT dbo.Subject (ClassId, Code, Name, SortOrder, TeacherStaffId)
SELECT c.ClassId, s.Code, s.Name, s.Ord,
       CASE s.Code WHEN 'BAN' THEN 'EMP-001' WHEN 'MAT' THEN 'EMP-002' WHEN 'ENG' THEN 'EMP-003' WHEN 'SCI' THEN 'EMP-004'
                   WHEN 'SOC' THEN 'EMP-005' WHEN 'ICT' THEN 'EMP-006' WHEN 'REL' THEN 'EMP-007' WHEN 'DRW' THEN 'EMP-008' END
FROM dbo.Class c
CROSS JOIN (VALUES ('BAN', N'Bangla', 1), ('ENG', N'English', 2), ('MAT', N'Mathematics', 3), ('SCI', N'Science', 4), ('SOC', N'Social Science', 5),
                   ('ICT', N'ICT', 6), ('REL', N'Religion', 7), ('DRW', N'Drawing', 8)) s(Code, Name, Ord)
WHERE (c.SortOrder <= 3 AND s.Code IN ('BAN', 'ENG', 'MAT', 'DRW'))
   OR (c.SortOrder BETWEEN 4 AND 5 AND s.Code IN ('BAN', 'ENG', 'MAT', 'REL'))
   OR (c.SortOrder BETWEEN 6 AND 8 AND s.Code IN ('BAN', 'ENG', 'MAT', 'SCI', 'SOC', 'REL'))
   OR (c.SortOrder >= 9 AND s.Code IN ('BAN', 'ENG', 'MAT', 'SCI', 'SOC', 'ICT', 'REL'));

SET IDENTITY_INSERT dbo.ExamTerm ON;
INSERT dbo.ExamTerm (TermId, Name, ExamYear, ExamDate, IsOpen, IsPublished, SortOrder) VALUES
 (1, N'1st Term', 2026, '2026-04-20', 0, 1, 1),
 (2, N'2nd Term (Half-yearly)', 2026, '2026-08-10', 0, 1, 2),
 (3, N'Annual Exam', 2026, '2026-11-25', 1, 0, 3);
SET IDENTITY_INSERT dbo.ExamTerm OFF;

/* marks of the two closed terms: each student has a steady level plus some noise; a few absents */
INSERT dbo.Mark (TermId, SubjectId, StudentId, Marks, IsAbsent, EnteredBy, EnteredAt)
SELECT t.TermId, sb.SubjectId, s.StudentId,
       CASE WHEN ABS(CHECKSUM(s.StudentId, sb.Code, t.TermId, 'ab')) % 60 = 0 THEN NULL
            ELSE ROUND(CASE WHEN c.SortOrder <= 3 THEN 50 ELSE 100 END *
                 (CASE WHEN x.p < 18 THEN 18 WHEN x.p > 99 THEN 99 ELSE x.p END) / 100.0, 0) END,
       CASE WHEN ABS(CHECKSUM(s.StudentId, sb.Code, t.TermId, 'ab')) % 60 = 0 THEN 1 ELSE 0 END,
       ISNULL(st.Name, N'Teacher'), DATEADD(DAY, 7, CAST(t.ExamDate AS DATETIME2(0)))
FROM dbo.ExamTerm t
JOIN dbo.Subject sb ON 1 = 1
JOIN dbo.Class c ON c.ClassId = sb.ClassId
JOIN dbo.Student s ON s.ClassId = sb.ClassId
LEFT JOIN dbo.Staff st ON st.StaffId = sb.TeacherStaffId
CROSS APPLY (SELECT 42 + ABS(CHECKSUM(s.StudentId, 'lvl')) % 50 + ABS(CHECKSUM(sb.Code, t.TermId, s.StudentId)) % 31 - 15 AS p) x
WHERE t.TermId IN (1, 2);
GO
