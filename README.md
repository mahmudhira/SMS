# Olympious SMS – Fees Module UI Prototype

Static, clickable UI prototype built with HTML, CSS, Bootstrap 5, and jQuery.

## Run
Open `index.html` in a browser by double-clicking it. You don't need a server or build step. You do need internet access, because the libraries load from CDNs.

- **Admin login:** `admin` / `123456`
- **Student login:** any Student ID, such as `20260904` or `20261302`, with password `123456`

## Structure
```
index.html            Login (Admin / Staff · Student toggle)
receipt.html          Printable money receipt (?no=RCP-2026-00001)
admin/                Dashboard, Fee Collection, Students, Bulk Add Students, Promotion,
                      Fee Components, Fee Configuration, Payable Months,
                      Adhoc Upload, Reports (?r=due|outstanding|students|
                      coll-student|coll-class|channel|waiver|promotion|expense|salary|
                      income-expense|att-student|att-staff), Staff, Salary Payment,
                      Expenditure, Student / Staff Attendance, Users & Access, Settings,
                      Exam Setup, Marks Entry, Results & Cards, Result Card (print)
student/              Dashboard, My Fees, Payment History, My Results, Profile
teacher/              Teacher Portal: Dashboard (Give My Attendance), Class Attendance,
                      My Class, Marks Entry, Holidays, My Profile (own attendance + salary/payslips)
assets/css/style.css  Theme and components
assets/img/            School logo: logo.webp (original), logo-512.webp (print), logo-160.webp (UI / favicon)
assets/js/data.js     Dummy data and fee engine (fee resolution, ledger, receipts)
assets/js/hr.js       Staff, salary, expenditure, attendance, users and menu access
assets/js/exam.js     Subjects, exam terms, full marks, subject teachers, marks, GPA and positions
assets/js/app.js      Shared helpers and the sidebar, topbar, and student navbar layout
```

## Notes
- Fee amount priority: **Student > Class + Category > Category > Class Default**. Each class has its own default amounts.
- Periodic components are set month-wise. For example, Exam Fee can be Jan ৳500, Jun ৳300, and Nov ৳1000, and each class can have different amounts.
- Monthly components are charged only in payable months. Each class has default months, and a student can have their own months instead.
- **Adhoc "Other":** pick it for a one-off charge and type the particulars, such as "Lost library book". The particulars appear in the ledger and on the receipt.
- **Fee collection:** the due breakdown is a month × fee-head grid. Months are ticked in order, so ticking Mar also ticks Jan and Feb, and paid months show a ✓ Paid mark.
- **Fee waiver:** enter a whole-taka **Waiver** amount in the payment panel and choose a reason. **Net Payable = Selected dues − Waiver + Fine**. A waiver lowers the due but is not counted as a collection. See **Reports → Waiver Report**.
- **Find and update a student:** on **Add Student**, type a Student ID and press Enter, or search by name or phone. The student's current details (class, session, paid, due) load into the form. Unsaved changes are listed, and **Update** shows a current → new table to confirm. **New student** clears the form.
- **Bulk add students:** go to **Students → Bulk Add Students**. Download the template, fill it, upload it, check the preview, and import. You can also download the new students' IDs and passwords.
- **Admission session:** Bulk Add and Add Student have a **Session** choice: 2026, the current session, or 2027, the next one. A 2027 student gets an ID starting with 2027, payable months Jan–Dec 2027 (shown as Advance), and the admission fee in 2027. The template has an optional per-row Session column.
- **Promotion moves the session:** promoting Class 5 (2026) creates Class 6 (2027). Payable months switch to the new class default for 2027, and student fee overrides are reset. The collection page then shows only the 2027 months, marked **Advance**, plus any unpaid due from the old session. Old payments do not appear there; see **Student profile → Payment History**, which has a session selector.
- **New adhoc heads:** in **Adhoc Fee Upload**, click **+ New head** next to the component box to add heads such as Game Fee or Note Book. You can also add them in **Fee Components**.
- Promotion is blocked while a student has any due. An admin can override this, but must give a reason.
- **Student status is Active or Inactive.** Class 10 is the final class, so on the Promotion page Class 10 goes to **Completed → Mark Inactive**. Older Class 10 batches are listed too. **Mark Inactive**, with a reason such as Transferred or Left school, works for any class, and **Reactivate** reverses it. The Students list has a Student Status filter, Active by default. Records and payment history are kept.
- **Staff:** **Staff & Accounts → Staff** holds teachers, accountant, manager, peon, guard, and any designation you add with **+ New**. Each staff member has a salary and the date it takes effect. **Salary → New salary revision** sets a new amount from an effective date, and the salary of a month is the one in effect on its last day.
- **Salary Payment:** choose the month, tick staff, and add any bonus or deduction. **Pay Selected** saves the payment and also posts one **Expenditure** entry per staff member, with category Salary, marked Auto. Paid rows show a payslip.
- **Expenditure:** add any expense with a date, category, a whole-taka amount, and remarks. For example: Tea / Snacks · ৳50 · "Cha". Quick-entry chips fill common bills. Manual entries can be edited or deleted. Salary entries are locked, because they come from Salary Payment. Add categories with **+ New**.
- **Attendance:**
  - **Student Attendance** is taken per date, class, and section, as Present, Absent, Late, or Leave.
  - **Staff Attendance** is taken per date, with an in-time. An in-time after 08:00 is marked Late.
  - Friday, Saturday, and holidays are off days.
- **Users & Access:** create a login for a teacher or staff member, choose a role (Admin, Manager, Accountant, Teacher, or Custom), and tick exactly which menus they get. A teacher can be limited to certain class-sections for attendance. The sidebar shows only the allowed menus, other pages show **Access denied**, and **Sign in as** lets you try a user.
  - Demo users, all with password 123456: `admin`, `selina` (Manager), `karim` (Accountant), `rahima` and `kamrul` (Teachers).
- **Holiday Calendar** (**Attendance → Holiday Calendar**): click a date to add a holiday, or add a date range (Fridays and Saturdays are skipped). Each holiday has a type: Govt., Religious, School vacation, Exam break, or Other. Holidays and weekends block attendance everywhere. Teachers can see the calendar but cannot change it.
- **Teacher Portal:** a user with the role **Teacher** signs in to `teacher/` and sees only their own things:
  - **Give My Attendance:** a one-click check-in. An in-time after 08:00 marks Late. It appears on Staff Attendance as a "self check-in".
  - Their class's student list, with this month's attendance %.
  - **Class Attendance** for their class.
  - Holidays.
  - **My Profile:** their own attendance calendar, salary history, payslips, and change password.
- **Class teacher:** set it in **Staff → Edit → Class Teacher of**, one teacher per class-section. **Users & Access** can give a teacher extra classes. The admin can still take any class's attendance, mark any teacher's attendance, edit holidays, and view everything.
  - Demo teachers: `rahima` (class teacher of 5-A, plus 5-B) and `kamrul` (class teacher of 10-A).
- **New reports:** Expenditure (by category), Salary (paid and unpaid months), Income vs Expense (monthly surplus or deficit), Student Attendance, and Staff Attendance. Each shows person-wise or date-wise figures with attendance %.
- **Void / unpay a payment made by mistake (Admin only):** every reversal asks for a reason (Entered by mistake, Wrong student / staff, Wrong amount, Duplicate entry, Payment failed, or Other with a note) and is recorded in **Reports → Void / Reversal Log**.
  - **Fee receipt:** void it from Student profile → Payment History, Fee Collection → Today, or the receipt page. Its fees become due again. The receipt stays on record with a red VOID stamp and no longer counts in collections or reports. New receipt numbers never reuse a voided number.
  - **Salary:** on the paid row in Salary Payment, or the locked salary row in Expenditure, click **Unpay**. The month shows unpaid again and its Salary expense is removed.
  - **Expense** (utility bill, tea, and so on): void the entry in Expenditure, and it leaves all totals.
  - **Reports keep showing voided items, marked so users can tell:**
    - **Collection · Student-wise** has a Status column (Paid, or a red **Void** badge with the reason and who voided it), with struck-out amounts and a red row, plus a Status filter (All / Paid / Void).
    - **Collection · Class-wise** and **Channel Summary** have a **Voided** column.
    - **Expenditure Report** shows voided expenses and reversed salaries as **Void** or **Unpaid (reversed)**.
    - **Salary Report** has a **Reversed (void)** column.
    - Student profile, the Student portal ("Void – cancelled by school"), and Fee Collection → Today show voided receipts struck out.
    - Totals always exclude voided items.
- **Logo:** the school logo appears in the sidebar, the portal navbars, the login page, the favicon, money receipts (header and watermark), payslips, and printed reports. To change it, go to **Settings → School Profile** and click the logo (max 600 KB); **Use default logo** restores the original.
- Changes such as collections, adhoc uploads, edits, and configuration are saved in the browser's `localStorage`. To clear them, use **Admin menu → Reset demo data**.
- The demo date is fixed at **06 Dec 2026**, in `assets/js/data.js`.
- **Exam & Result** (sidebar section):
  - **Exam Setup → Subjects & Teachers:** pick a class and add, rename, reorder, or remove its subjects, e.g. KG: Bangla, English, Math. Tag each subject to a teacher, e.g. KG English → Shirin Sultana, Class 6 Math → Kamrul Hasan. **Copy to other classes** reuses a subject list.
  - **Exam Terms:** add terms such as 1st Term, 2nd Term, or Annual, each with an exam date and classes (none ticked = all classes). **Marks entry Open/Closed:** a closed term is read-only for teachers, but the admin can still correct it. **Published** marks a term's result as final.
  - **Full Marks:** per term and class, the full and pass mark of every subject, e.g. Bangla 1st Term 100, pass 33. The pass mark defaults to 33%, and full mark 0 means the subject is not examined that term. **Save & copy** applies the marks to other classes.
  - **Teacher-wise:** shows which subjects each teacher has.
  - **Marks Entry:** choose term, class, subject, and section, then type marks, or **AB** for absent. The grade shows as you type; Enter moves down; marks above the full mark are refused.
  - **Teacher access:** a teacher's portal has **Marks Entry** listing only their tagged subjects, with progress per term. They can enter marks only for those subjects, and only while the term is Open.
  - **Results & Cards:** the class/section tabulation shows each subject's marks and grade, Total, %, GPA (5-point scale; F in any subject = Failed), grade, and class and section merit position (GPA, then total). It also has a subject-wise summary and a list of pending sheets with the teacher's name. Export and print are available.
  - **Result Card:** print one student's card (**Card** button, or search a student) or **all cards** of a class/section, one per A4 page. Each card has the logo, student info, a subject table, GPA, grade, result, positions, remarks, the grading scale, and signatures. **All terms (combined)** prints a progress report across every term.
  - **Student portal → My Results:** the student sees a tile for each exam term with GPA, grade, position and Passed/Failed, and can view, print or save as PDF the same result card the admin prints. **All published exams** shows a combined progress report. Only **Published** terms are shown; others say "Not published". The student dashboard also shows the latest result.
