# Olympious SMS – ASP.NET Core (Razor Pages) + SQL Server

This is the dynamic version of the Olympious High School management system. Every database read and write goes through a stored procedure, called with Dapper.

## Requirements
- .NET 9 SDK
- SQL Server LocalDB (`(localdb)\MSSQLLocalDB`). LocalDB comes with Visual Studio or SQL Server Express.

## Run
```bash
cd SmsWeb
dotnet run
```
Then open http://localhost:5054.

- The first run creates the database **OlympiousSMS** on LocalDB, then runs the scripts in `Database/`: tables, stored procedures, then demo data.
- Every later run re-applies the procedures and adds any missing newer tables (`04_Modules.sql`), so an existing database is upgraded in place. Demo data for the newer modules (`06_ModuleSeed.sql`) is added only while those tables are empty.
- When you run a script by hand with `sqlcmd`, add `-I -f 65001` (quoted identifiers on, UTF-8 file), otherwise filtered indexes fail and characters such as – are stored wrongly.
- To start fresh, drop the database and run the app again:
  ```bash
  sqlcmd -S "(localdb)\MSSQLLocalDB" -E -Q "DROP DATABASE OlympiousSMS"
  ```
- `Database/backup/OlympiousSMS.bak` is a full backup of the current data (27 Dec 2026, with Exam Setup). To use that data instead of the demo seed, restore it before the first run (change the path to your copy):
  ```bash
  sqlcmd -S "(localdb)\MSSQLLocalDB" -E -Q "RESTORE DATABASE OlympiousSMS FROM DISK = N'D:\path\to\SmsWeb\Database\backup\OlympiousSMS.bak' WITH REPLACE, MOVE 'OlympiousSMS' TO N'%USERPROFILE%\OlympiousSMS.mdf', MOVE 'OlympiousSMS_log' TO N'%USERPROFILE%\OlympiousSMS_log.ldf'"
  ```
- The connection string is in `appsettings.json` under `ConnectionStrings:Sms`.

## Logins
There are two separate login pages, each with its own cookie.

| Page | URL | Who | Demo |
|---|---|---|---|
| Admin / Staff Login (default) | `/` → `/Account/Login` | Admin, Manager, Accountant, Teacher | `admin`, `selina`, `karim`, `rahima`, `kamrul` · password `1` |
| Student Login | `/Student/Login` | Students | Student ID such as `20260803`, password `1` |

Each login page has a link to the other one.

Role access:
- **Admin:** everything.
- **Manager:** everything except Users and Settings.
- **Accountant:** fee collection, students, salary, expenditure and finance reports.
- **Teacher:** a dashboard with self check-in and their subjects; marks entry for the subjects tagged to them while the term is open; attendance of the class they are class teacher of; the holiday calendar; and My Profile (own attendance and payslips).

Admin-managed lists: **Settings** has Student categories, Waiver reasons, Notice categories and Staff designations. Each can be added, renamed, ordered and removed there, or from the small **Manage** button beside the dropdown on Add Student, the Cash Counter waiver box, New Notice and Add Staff (shown only to users who may open Settings). Built-in items (the default student category, the waiver reason "Other", the notice categories General and Exam Routine, the designations Principal, Assistant Principal and Teacher, which mark teaching staff) cannot be removed. Renaming a designation renames it on its staff; one that staff still have cannot be removed.

Periodic fee month amounts: in **Fee Components**, a Periodic component takes an amount for each ticked month (e.g. Session Fee: January ৳ 2,000, July ৳ 1,000). That amount applies to every class unless Fee Configuration sets a class / category amount for that month (priority: Student > Class + Category > Category > Class Default > Component).

Staff profile: in **Staff**, each staff member can have a photo (chosen, cropped to a square in the browser and saved as a 320 × 320 WebP of a few KB under wwwroot/uploads/staff), education rows (exam / degree, institute, board / university, year, result) and, for teachers and principals, optional remarks with ready-made suggestions. Photo, education and remarks also show on the teacher's My Profile. Designations now include Principal and Assistant Principal (they can be class teachers and take routine / subjects).

Leave management: staff apply from **My Leave** (any login linked to a staff record, e.g. teachers), or the office enters leave for anyone in **Attendance → Leave Management** (optionally approving it at once). The office approves, rejects (with a reason) or cancels; approved days are marked as Leave in staff attendance and a cancel takes them back. Only school days count (weekends and holidays are skipped). Leave types and their yearly days (0 = no limit) are set in the Leave types tab; balances are checked when applying and approving. Pending requests show on the dashboard. The apply form has a range-picker calendar (weekends / holidays greyed and not counted, the staff member's other leave marked, quick Today / Tomorrow / Next week); the Calendar tab (office) and My Leave show a month view of who is on leave, and a pending leave can be approved or rejected straight from it.

Student Attendance: pick the class (required) and press **Search** to load the sheet; the "All classes" summary loads separately after the page shows.

Per-user menu access: in **Users & Access**, each Admin, Manager or Accountant user can be limited to chosen menus (for example a second admin with only Add Student and Fee Collection). A user cannot open a page whose menu is not ticked, even by typing its URL. No menu list means every menu of the role. A teacher always uses the teacher portal menus.

## Features
- **Dashboard:** KPIs, monthly collection chart, collection by channel, recent receipts, class-wise due, this month's expense, net for the year, last month's unpaid salaries and today's attendance.
- **Students:**
  - List with Class / Section / Category / Fee Status / Student Status filters and export.
  - **Add / Update Student** works like the template form: find a student by ID or name/phone, see the current details with a live list of unsaved changes, confirm the changes before saving. Fields: photo, Student ID (auto-generated, editable), name, date of birth, gender, blood group, class, section, roll, **category**, session, admission date, status with inactive reason/note, **father's name, mother's name**, guardian, relation, phone, email, address, payable months, student-specific fee amounts and the portal password (default 1).
  - Student photos are saved under `wwwroot/uploads/students/`.
  - The profile (template layout) shows the details with father's and mother's name, the effective fee structure with its source, payable months, and tabs for the fee ledger, payment history and promotion history per session. It also shows payment history, result cards, attendance, payable months and class history. It can mark the student Active/Inactive, reset the password or give the student own payable months.
  - **Bulk add** from an Excel / CSV template (read in the browser, every row checked again on the server; rows with problems are listed and skipped).
  - **Promotion** to the next class and session. A student with dues is blocked unless an override reason is given; Class 10 is marked completed. The old class is kept, so past results and result cards still work. A promotion can be undone while nothing was collected for the new session.
- **Fee setup:**
  - **Fee Components** have a code, type (Monthly, One-time, Periodic with its charge months, or Adhoc), due day, late fine and description. They can be switched on/off or deleted (only while nothing was collected).
  - **Fee Configuration** has tabs for Class-wise Default, Class + Category, By Category and an Effective Preview. Priority: Student > Class + Category > Category > Class Default. Saving re-prices every unpaid charge.
  - Charges start from the admission month; a one-time fee is charged in the admission month of the admission session.
  - **Payable months** per class (e.g. Jan–Oct for SSC candidates) or per student. Unpaid monthly charges of removed months are dropped.
  - **Adhoc fee upload:** charge many students at once from a sheet.
- **Fee collection:**
  - Month-wise due breakdown. Months are selected in order, so ticking a later month ticks the earlier ones.
  - Whole-taka waiver (needs a reason) and late fine (the **auto** link adds the late fine of the selected overdue fees). Cash is the default channel.
  - You can add a one-off charge. Saving opens the printable receipt with the school logo.
- **Void (Admin):** a receipt can be voided with a reason. Its fees become due again, and the receipt shows **VOID** in reports and the student portal.
- **Staff & accounts:**
  - Salary revisions with an effective date (the salary of a month is the one in effect on its last day).
  - **Salary payment** per month with bonus, deduction and note; each payment posts an expense in category Salary. Printable payslip. Admin can **unpay** a salary paid by mistake.
  - **Expenditure:** daily expenses with categories, quick buttons, edit, and void (Admin).
- **Attendance:**
  - **Holiday calendar** (Friday and Saturday are weekends); no attendance is taken on off days.
  - **Student attendance** per class-section and day (Present / Absent / Late / Leave), with an overview of all classes.
  - **Staff attendance** with arrival time; teachers can check in themselves (after 08:00 counts as late).
- **Reports:**
  - Collection report: date, class, channel and status filters. Voided receipts show status Void and are not counted.
  - Due list, waiver report, salary report (staff × month), income vs expense (with chart), student and staff attendance, promotion report.
  - **Void / reversal log:** void receipts, unpaid salaries and void expenses with who and why.
- **Exam & Result:**
  - **Exam Setup** (one page, four tabs):
    - Subjects & Teachers: class-wise subjects, rename inline, tag a teacher, reorder, copy a class's list to other classes.
    - Exam Terms: Open/Closed (marks entry), Published (visible to students), the classes the exam is held for (none = all), and entry progress in mark sheets.
    - Full Marks: full and pass mark per term and class (0 = not examined), with save & copy to other classes.
    - Teacher-wise: set the **class teacher** of every class-section (one teacher can lead several classes), and tag any subjects of any class to a teacher.
  - Marks entry with live grades.
  - Tabulation with GPA-5, grade, and class and section positions.
  - Printable result cards for one student or a whole class, plus a combined progress report.
- **Sections:** the admin sets the section names in **Settings → Sections** (A, B, C … or names like Joba, Dolon Chapa), their order, and switches them on/off. Every class uses the same list (Add Student, Bulk Add, filters, attendance, class teachers, routines, results). Renaming a section carries the new name to all records; a used section cannot be deleted.
- **Shifts & school days:**
  - The school runs one or more shifts (Morning, Day …), added, renamed or switched off in Class Routine → Days, Shifts & Periods. With one active shift the shift choice is hidden everywhere.
  - Every student has a shift (Add / Update Student, Bulk Add column **Shift**, student list filter). Roll numbers are unique per class, section and shift; class teachers, attendance and routines are per class-section **and shift**.
  - School days of the week are set there too (e.g. Sat – Thu or Sun – Thu); the other days are weekends for the routine, attendance and the holiday calendar.
- **Class Routine:**
  - Periods with times for each shift (copy them from another shift with a new start time); tiffin / prayer marked as a break.
  - Weekly routine for the school days per class-section and shift: subject, teacher (filled from the subject teacher) and room. A teacher who is busy in another class at an overlapping time (in any shift) is flagged and cannot be saved. Copy from the other section, clear, print.
  - Teacher-wise view with periods a week. Teachers see **My Routine**; students see their class routine. Both dashboards show today's classes.
- **Notice Board:** notices for everyone, students only or staff only, optionally for selected classes. Categories (Exam Routine, Exam, Holiday, Event, Fees …), publish / show-until dates, pin to top, an attachment (PDF, image, Word, Excel up to 5 MB, saved under `wwwroot/uploads/notices/`) and an exam schedule table that can be filled from a class's subjects. Shown on the student portal, the teacher portal and the dashboards.
- **Student portal:** dashboard (today's classes, notices), my fees, payment history (receipts), my results (published terms only), my attendance (month calendar), class routine, notices, my profile, and change password.
- **Staff, Users & Access, Settings** (school profile, sections).

## Structure
```
Database/01_Schema.sql      tables and table types
Database/02_Procedures.sql  all stored procedures (usp_*) and the vw_StudentFee view
Database/03_Seed.sql        demo data: 13 classes, 130 students, staff, users, fees, receipts, exams and marks
Database/04_Modules.sql     tables for salary, expenditure, holidays, attendance, payable months and promotion (idempotent)
Database/05_ModuleProcedures.sql  their stored procedures and reports
Database/06_ModuleSeed.sql  demo salaries and expenses (Jan–Nov), holidays and attendance (Nov–Dec)
Data/Db.cs                  Dapper wrapper; every call is CommandType.StoredProcedure
Data/DbInitializer.cs       creates the database and applies the scripts
Services/ResultService.cs   GPA, grade and merit positions
Services/Menu.cs            sidebar menu and role access
Pages/Account/*             admin/staff login
Pages/Student/*             student login and portal
Pages/Admin/*               admin panel
Pages/Receipt.cshtml        printable receipt (staff, or the student who owns it)
```
