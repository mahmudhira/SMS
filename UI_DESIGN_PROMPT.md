# Full Build Prompt: Olympious High School, Fees Management System

## 1. Role and Goal
You are a senior UI/UX designer and frontend developer. Build a complete, clickable, **static web prototype** of a School Management System for **Olympious High School** (short name **OH**). The system focuses on student fees. Every screen must work with realistic dummy data and need no backend. Keep user changes in `localStorage`, so the demo behaves like a real app.

## 2. Tech Stack (strict)
- HTML5, CSS3, **Bootstrap 5.3**, **jQuery 3.7**. Do not use React, Vue, Angular or any build tool.
- **Bootstrap Icons**, and the **Inter** font from Google Fonts.
- **DataTables 2** for search, sort, paging and Excel export.
- **Select2** with the bootstrap-5 theme, for searchable dropdowns.
- **SweetAlert2** for confirmations and alerts.
- **SheetJS (xlsx)** to download and upload Excel files in the browser.
- **Chart.js 4**, for the dashboard and reports only.
- Load every library from a CDN.
- Each page is a standalone `.html` file that shares `assets/css/style.css`, `assets/js/data.js` and `assets/js/app.js`.
- **The app must work when a page is opened straight from disk (`file://`).** So do not use `$.load()` or `fetch` for partials. Render the sidebar, topbar and navbar from JavaScript instead, using `data-*` attributes on `<body>`, for example `data-page="collection"` and `data-title="Fee Collection"`.
- Use Bangladeshi names, the BDT currency (`৳`, with lakh grouping such as `1,25,000`) and classes from **Play to Class 10**.

## 3. School Profile (defaults, editable in Settings)
- Name: **Olympious High School**. Short name and logo initials: **OH**.
- Email: info@olympious.edu.bd. Give dummy values for phone, address, EIIN and the receipt footer text.
- Page titles follow the pattern `<Page> · Olympious SMS`.
- Store the profile under the localStorage key `sms_school_v2`, so that an older saved profile cannot override the defaults.
- Academic year **2026**. Use a fixed demo "today" of **06 Dec 2026**, so the due figures never change between runs.

## 4. Design Language
- Clean, modern admin look on a light theme:
  - Primary: deep blue `#1E3A8A`
  - Accent: teal `#0D9488`
  - Success: green. Warning: amber. Danger: red.
- Sidebar: dark navy, fixed on the left. It collapses to icons only, and becomes an off-canvas panel on mobile.
- Topbar:
  - The page title and a breadcrumb.
  - An academic year selector.
  - A notifications bell.
  - A profile dropdown, which contains **"Reset demo data"**.
- Cards with soft shadows, 10–12px corner radius and an 8px spacing scale.
- Use soft badges with a tinted background and darker text:
  - Paid: green
  - Partial: amber
  - Due: red
  - Waived: grey
  - Blocked / Not Promoted: red outline
- Fee type badges:
  - One-time: indigo
  - Monthly: blue
  - Periodic: purple
  - Adhoc: orange
- Source badges show which rule set an amount: Student, Class + Category, Category, Class Default, Not set.
- Fully responsive, with tables that scroll horizontally. Accessibility: labels on every input, visible focus states and AA contrast.
- Print CSS (`@media print`) for receipts and reports. Hide the sidebar, buttons and filters when printing.

### Transition UI (motion)
Use subtle, fast motion (150–500ms, ease-out `cubic-bezier(.22,.61,.36,1)`), built with CSS and a little jQuery:
- **Page enter:** the content fades up 10px.
- **Page leave:** when an internal link is clicked, the content fades out and a thin teal **progress bar** appears at the top. Then the browser navigates (about 170ms).
- **Staggered cards:** KPI cards, chart cards and page headers fade up one after another, each about 55ms later than the one before.
- **KPI numbers count up** from 0 with an ease-out (৳ format kept).
- **Cards:** lift on hover (translateY(-3px) and a deeper shadow). KPI icons scale up and tilt slightly.
- **Buttons:** press scale (.97) and a soft coloured shadow on hover.
- **Sidebar links:** padding slides on hover and the icon pops. Width animates when the sidebar collapses. The mobile backdrop fades in.
- **Dropdowns** drop in. **Tab panes** fade up. **Modals** rise and scale in.
- **Alerts** pop in. The notification dot pulses.
- **DataTable rows** slide in on every redraw (paging, search, filter).
- **Value flash:** a teal highlight when a live total changes, such as the collection total.
- **Collection:** when a student is loaded, the work area fades in and its cards animate in.
- **Login:** features stagger in and the form pops in. **Receipt:** pops in.
- A skeleton shimmer class for loading placeholders.
- Respect `prefers-reduced-motion`, which turns all motion off. Disable animations when printing.

## 5. Users and Login
- **index.html** is a login card with an **Admin / Staff** and **Student** toggle.
  - Admin / Staff: `admin` / `123456`, or any user made in **Users & Access**: `selina` (Manager), `karim` (Accountant), `rahima` and `kamrul` (Teachers), all with password `123456`. `SMS.login()` checks the username, the password, and that the user is active, stores `sms_user`, and sends the user to their home menu.
  - Each user sees only the menus the admin gave them (`user.menus`). `SMS.can(pageId)` guards each page; a denied page shows an **Access denied** card. Pages that are not in the menu inherit their parent's permission, for example student-profile from students.
  - Student: a Student ID such as `20260904`, with the password `123456`.
  - Save the role and the raw student ID in localStorage, then redirect to `admin/dashboard.html` or `student/dashboard.html`.
- Student IDs use the format `YYYY + class index (2 digits) + serial (2 digits)`. For example, `20260904` is the 4th student of Class 7 in 2026.

---

## 6. Data Model (`assets/js/data.js` → `window.SMS`)

Generate the dummy data with a **seeded random** function, so it is the same on every load. Merge user changes from localStorage (`sms_*` keys) on top of it.

### Master data
- **Classes (13):** Play, Nursery, KG, Class 1 – Class 10.
- **Sections:** A and B.
- **Categories:** General, Sibling, Staff Child, Freedom Fighter, Scholarship.
- **Payment channels:** Cash, Bank, bKash, Nagad, Card. Each has its own icon and colour.
- **Students:** about 10–20 per class. Fields:
  - id, name, photo (initials avatar), gender, DOB
  - class, section, roll, category, admission date
  - guardian name, phone and email; address
  - status (Active/Inactive), password
  - `months` (null means the student follows the class default)

### Fee components
| Code | Name | Type | Months |
|---|---|---|---|
| ADM | Admission Fee | One-time | – |
| SES | Session Fee | Periodic | Jan |
| TUI | Tuition Fee | Monthly | payable months |
| EXM | Exam Fee | Periodic | Jan, Jun, Nov |
| ABS | Absent Fine | Adhoc | – |
| PIC | Picnic Fee | Adhoc | – |
| OTH | Other | Adhoc | – (admin writes the **particulars**, e.g. "ID card replacement") |

Component fields: id, code, name, type, months (Periodic only), dueDay, lateFine, active, description.

### Fee rules (the most important part)
Store each rule as `{ comp, scope, key, month, amount }`. Persist the list under `sms_fee_rules_v2`.
- `scope` is one of:
  - `'class'`: key is the class name. This is the **Default** layer.
  - `'category'`: key is the category name.
  - `'classcat'`: key is `"Class 10|Staff Child"`.
- `month` is `null` for non-periodic components. For **Periodic** components it is `0–11`, so every charge month can have **its own amount**, for example Exam Fee: Jan ৳500, Jun ৳300, Nov ৳1000.
- When rules load, a Periodic rule with `month:null` must be expanded into one rule per charge month.
- **Resolution priority** (`resolveFee(compId, student, month)` → `{amount, source}`):
  **Student override → Class + Category → Category → Class Default → Not set.**
  - Within one scope, a rule for the exact month wins over an all-month rule.
- Seed rules:
  - Class Default for **every class**:
    - ADM: 5,000 (6,000 for Class 9–10)
    - SES: 3,000
    - TUI: rises by class
  - Class Default for EXM, by class band:

    | Class band | Jan | Jun | Nov |
    |---|---|---|---|
    | Play – Class 5 | 500 | 300 | 1,000 |
    | Class 6 – 8 | 700 | 500 | 1,200 |
    | Class 9 – 10 | 900 | 600 | 1,500 |
  - Category: Staff Child TUI 500, Freedom Fighter TUI 800, Scholarship TUI 0, Sibling ADM 2,500.
  - Class + Category: `Class 10|Staff Child` TUI 1,000, and `Class 10|Freedom Fighter` EXM Nov 600.
- **Student overrides** are per component, with an optional month for Periodic components. They are edited on the student form.

### Payable months
- Each class has a default list of payable months, with all 12 as the default.
- A student can override it with their own list. Monthly components charge only in the payable months.

### Ledger engine
- `charges(student)` builds the charge lines:
  - **One-time:** charged once, in the admission month.
  - **Monthly:** charged in each payable month up to the current month.
  - **Periodic:** charged in each of the component's months that has passed, using that month's resolved amount.
  - **Adhoc:** the assigned entries.
- Every line has a stable item key, for example `TUI-2026-03`.
- `ledger(sid)` returns the lines with payable, paid, due and status, plus totals. Paid amounts come from receipts matched by item key. Cache the result, and clear the cache when data changes.
- **Receipts:**
  - Fields: `{no:'RCP-2026-xxxxx', sid, date, items[{key, amount, waive}], total, waiver, waiveReason, waiveNote, fine, channel, ref, remarks, by}`.
  - Ledger due = payable − paid − waived.
  - Seed a history of receipts in all channels. Some are partial, and **none is dated after the demo date**.
- **Partial payments** pay the **oldest due first**.
- API:
  - Data changes: `addReceipt`, `addAdhoc`, `saveStudent`, `saveComponents`, `saveFeeRules`, `saveClassMonths`, `saveSchool`, `addPromotions`.
  - Helpers: `nextClass`, `nextStudentId`, `reset()`.

## 7. Shared Helpers (`assets/js/app.js` → `window.App`)
- Formatting:
  - `money()` formats ৳ with lakh grouping.
  - `words()` writes an amount in words in the BD style (lakh/crore), for receipts.
  - `date()`, `esc()` and `qs()` (query string).
- Badges: `badge`, `statusBadge`, `typeBadge`, `sourceBadge`, `channelBadge`.
  - `feeText()` writes a periodic fee as "Jan ৳500 · Jun ৳300 · Nov ৳1,000".
- People: `avatar()` and `person()`, which shows an avatar with the name and ID.
- Feedback: `toast()` and `confirm()` (SweetAlert2).
- Tables: `dt()` holds the DataTables defaults.
  - `exportDT()` exports the rendered cell text and skips `.no-export` columns.
  - `exportAOA()` writes an XLSX file.
- Forms: `options()`, `monthOptions()`, `monthGrid()`, `checkedMonths()`, `monthList()`.
- `studentPicker()` is a Select2 picker that matches on ID, name or phone.
- Layout renderers for the admin sidebar and topbar, built from an `adminMenu` array, and for the student top navbar. The sidebar brand shows the logo and the school name.
- Auth guard: redirect to the login page when no role is stored. `App.currentStudent()` returns the logged-in student.

---

## 8. ADMIN PANEL

### 8.1 Dashboard
- KPI cards:
  - Total Students
  - Today's Collection
  - This Month's Collection
  - Total Outstanding
  - Students with Due
- Charts:
  - Monthly collection: a bar chart for Jan–Dec.
  - Collection by component: a doughnut.
  - Class-wise due: a horizontal bar chart.
- Recent collections (the last 10, with a link to each receipt) and **Top due students**.
- Quick actions: Collect Fee, Add Student, Upload Adhoc.

### 8.2 Students
- **List:**
  - A DataTable with filters for Class, Section, Category and Status.
  - Columns:
    - ID
    - Photo and Name
    - Class-Section
    - Roll
    - Category
    - Guardian Phone
    - **Due**
    - Status
    - Actions: View, Edit, Collect
  - Export to Excel.
- **Bulk Add Students** (`student-bulk.html`, also in the sidebar): a 4-step wizard.
  - An **Admission Session** toggle sits above the wizard: the current year (2026) or the next session (2027). The template has an optional **Session** column, pre-filled with the chosen session; a blank cell uses the toggle.
  - A 2027 student gets session 2027 and an ID starting with 2027. Their payable months are Jan–Dec 2027, shown as **Advance**, and the admission fee is charged in 2027 (`admSession`).
  - Rolls must be unique per session + class + section. An admission date after the session is an error.
  - Changing the toggle re-validates the preview. The result table shows Session, the payable months with their total, and the due now.
  - The single **Add Student** form has the same **Session** select. When updating, it is read-only, because the session changes only through Promotion.
  1. **Download a sample template** (.xlsx or .csv). It has a Students sheet and an Instructions sheet with allowed values. Options: pre-fill a class and section, choose the number of blank rows, and include example rows.
  2. **Upload** by drag-and-drop. Headers are matched by name, so column order does not matter. Accept M/F, a class given as a bare number, and phone numbers missing their leading 0.
  3. **Preview and validate.**
     - Errors (red, skipped): name, gender, class, section, roll, category, guardian and phone are required. A roll already used in the class and section, a duplicate or existing ID, and a bad date or email are errors.
     - Warnings (amber): no date of birth, or a possible duplicate student.
     - Filters: All / Errors / Warnings. Download the error sheet. Option to skip rows with warnings.
  4. **Done.** Show the created students with auto-generated IDs (class-wise), passwords and opening due. Offer a **credentials Excel** download.
- **Add / Update** (`student-form.html?id=`): a **Find student to update** bar at the top. Type the Student ID and press Enter, or use the Select2 picker by name or phone, or click **New student**.
  - Loading a student fills the form and shows a **current-details card**: photo, ID, class, session, roll, category, guardian, paid, due, status, and Profile / Collect links.
  - The ID becomes read-only, and the URL updates to `?id=`. A live **unsaved changes** list is shown, with a warning on leaving the page.
  - **Update** asks for confirmation with a *Field · Current → New* table, and warns when class, category, months or fees change. "Nothing has changed" is refused.
  - A roll already used in the same class, section and session is refused. Discard changes reloads the student.
- Form fields:
  - Fields:
    - Auto Student ID, name, photo upload with preview, DOB, gender
    - Class, section, roll, category, admission date
    - Guardian details, address, password
  - **Payable months:** a "Use class default" switch. When it is off, show a 12-month checkbox grid.
  - **Fee overrides:** a table of components that shows each component's current effective amount and its source. The admin can set a student-specific amount, per month for periodic components.
- **Profile** (`student-profile.html?id=`):
  - An info card, and summary cards for Payable, Paid and Due.
  - Tabs:
    - **Ledger**
    - **Payment History**, with channel badges and receipt links
    - **Promotion History**
    - **Effective Fee Structure**, which shows each component's amount with a source badge
  - Buttons: Collect and Edit.

### 8.3 Fee Components
- Table columns: Code, Name, Type badge, Months, Due day, Late fine, Status, Actions.
- Add / Edit modal: name, code, **type choice cards** (an icon and a one-line description for each of One-time, Monthly, Periodic and Adhoc), due day, late fine, active switch and description.
- Use jQuery to show or hide fields by type. **Periodic** shows a Jan–Dec month grid, and at least one month is required.

### 8.4 Fee Configuration (amount setup)
- An info banner explains the priority: **Student → Class + Category → Category → Class Default**.
- Tabs. A URL hash such as `#tCC` opens a tab directly.
  1. **Class-wise Default:**
     - A matrix with **components as rows** and **classes as columns**, with an editable amount in each cell.
     - **Each Periodic component gets one row per charge month**, labelled with a month badge (Exam Fee · Jan / Jun / Nov), so every month can have a different amount.
     - Helpers: **copy one class to another**, plus **fill row** and **clear row** for each row.
  2. **Class + Category** (required):
     - A category selector that shows how many rules each category has.
     - A matrix of components (with month rows for periodic) × classes.
     - An empty cell shows the **inherited amount as a light placeholder**. A cell that holds an override is highlighted.
     - Below the matrix, a list of all Class + Category rules, each with a delete button.
     - Typing into a cell must not re-render the matrix, so focus is kept.
  3. **By Category:** a matrix of components × categories, which applies to all classes.
  4. **Effective Preview:**
     - Pick a class and a category.
     - Show each component's resolved amount, per month for periodic components, with its source badge.
     - Show the **estimated yearly total**.
- Note: there is **no separate "By Class" tab**, because the default is already class-wise.
- A sticky **Save all** button and a **Discard** button. Show a dirty indicator, and warn on `beforeunload` when there are unsaved changes.

### 8.5 Class Payable Months
- Select a class to see a 12-month toggle grid, then save it as that class's default.
- Below it, a table of the class's students. It shows **Class default** or **Custom (n months)** for each student, with an edit link.

### 8.6 Adhoc Fee Upload
A 4-step wizard with a stepper:
1. **Select** an Adhoc component, a class, an optional section, a month and remarks.
2. **Download the Excel template.** It is prefilled with Student ID, Name, Class, Section, Roll, Component and Month, plus an empty **Amount** column.
3. **Upload** the filled file through a drag-and-drop zone, then parse it with SheetJS.
4. **Preview and validate.**
   - Highlight invalid rows in red: an unknown ID, a student in the wrong class, or an amount that is negative or not a number.
   - Skip blank amounts.
   - Show a summary of valid rows, invalid rows and the total amount, then **Confirm**.

Also on this page:
- When the **Other** component is chosen, a required **Particulars** field appears. The template gets a Particulars column that can be edited per row, and the ledger and receipt show "Other – <particulars>".
- **+ New head:** the admin can add a new adhoc head (name, code and description; duplicates are refused), such as Game Fee or Note Book, straight from the component box. It is saved to Fee Components.
- **Manual entry** for one student, using the student picker, component, month, amount and remarks.
- **Upload history**: date, component, class, rows, total and uploaded by.

### 8.7 Fee Collection (cash counter): the key screen
- A large search box: type a Student ID and press Enter, or use the Select2 autocomplete by name or phone. Support `?id=` in the URL.
- **Student card:** photo, name, ID, class/section/roll, category, guardian phone and **Total Due** as a large red figure.
- **Due Breakdown is a matrix:** one row per **month** (Jan 2026, Feb 2026 …) and one column per **fee head** charged this year (Session Fee, Tuition Fee, Exam Fee, adhoc heads …), then Total Due and Status.
  - Each cell shows the due amount. A partly paid cell also shows the paid amount underneath. A paid cell shows a green ✓ and a waived cell a "W". A head not charged that month shows "—".
  - A month that is fully paid shows a **Paid** mark (✓ instead of a checkbox) and cannot be selected.
  - **Months are selected in sequence.** Ticking a month also ticks every earlier unpaid month, and unticking a month unticks every later one. "Select overdue" and "Clear" helpers.
  - The footer shows the selected total per fee head and overall.
- **Waiver:** one whole-taka amount (no percentage) in the payment panel. **Net Payable = Selected dues − Waiver + Late fine**, and the formula is shown under the total.
  - A waiver cannot be more than the selected dues. A reason is required, and Other needs details.
  - The waiver is applied to the latest selected months first. Cash then pays from the oldest month.
  - A waiver-only transaction (no cash) is allowed, with channel "Waiver". Waived amounts reduce the due but are not counted as collection.
- **Sticky payment panel:**
  - Shows the selected total, waiver, fine, **Amount received** and the change or the amount remaining.
  - **Channel:** Cash by default, or Bank, bKash, Nagad or Card.
  - Also the reference number, remarks, and a **Collect & Print** button.
- **Partial payment:** allocate the money to the oldest selected dues first.
- After saving, show a SweetAlert confirmation and open the **printable money receipt**.

### 8.8 Money Receipt (`receipt.html?no=`)
- Sized for A5 and thermal printers. Contents:
  - The school header with the logo, name and address.
  - The receipt number and date/time.
  - Student info.
  - Itemized lines, then the subtotal, discount, fine and **total in figures and words**.
  - The channel and reference, the collector, and a footer.
- A **PAID** stamp that does not overlap the content.
- Print and Back buttons.

### 8.9 Promotion
- Select a From class and section, a To class (defaulting to the next class) and the academic year.
- Student table columns: ID, Name, Current class, **Outstanding due**, Eligibility.
- **Any student with a due is blocked automatically:**
  - Show a red "Blocked – Due ৳x" badge.
  - Disable the checkbox.
  - Add a Collect link.
- Summary: Eligible X, Blocked Y. Bulk-select the eligible students, then **Promote** with a confirmation.
- **Admin override:** the admin can promote a blocked student, but must give a reason. Record the reason in the promotion history.

### 8.9.1 Academic session on promotion
- Each student has a **session** (academic year). Promoting moves the student to the next class **and** the next session, for example Class 5 · 2026 → Class 6 · 2027.
- The old class, section, roll, payable months and fee overrides are archived in `student.history`.
- Payable months switch to the new class default for the new year, and student overrides are reset.
- **Ledger:** `ledger(sid)` covers the current session up to today, plus unpaid lines of older sessions (**arrears**, tagged "Prev. session"). `.upcoming` holds future months for advance payment. `ledger(sid, year)` returns one session, for history.
- **Collection page:** shows only the current session months (future months tagged **Advance**, unticked by default) and any arrears. Paid months of old sessions are hidden.
- **Student profile:** a session selector (2027 · Class 6 / 2026 · Class 5 / All sessions) on the Fee Ledger and Payment History tabs. `#history` opens the Payment History tab. The promotion timeline is built from the real session records.

### 8.9.2 Student status: Active / Inactive
- A student's status is either **Active** or **Inactive**. Inactive stores `inactiveReason` (Completed Class 10, Transferred, Left school, Long absence, Other), plus `inactiveNote` (required for Other), `inactiveDate`, and `completedYear` when Class 10 is completed. Records, dues and payment history are kept.
- **Promotion, Class 10 (the final class):** the To Class is **Completed → Mark Inactive**, with an info banner and the button **Mark Completed & Inactive**. Class and session do not change; the status becomes Inactive (Completed Class 10 · year). Older Class 10 batches (session before the current year) that are still Active are listed too, tagged **Old batch · year**. The due block and override rules apply as usual.
- **Promotion, any class:** **Mark Inactive** sets selected students Inactive with a reason and a note. Inactive rows are greyed out and cannot be selected; their **Reactivate** button makes them Active again.
- **Student form:** the Status select is Active or Inactive. Choosing Inactive shows the Reason and Note fields; going back to Active clears them.
- **Students list:** a **Student Status** filter (Active by default, Inactive, or All). Inactive students show an Inactive badge with their reason.
- **Dashboard:** the **Active Students** count, with the number of inactive students below it. The student picker tags inactive students. Their dues stay collectable.

### 8.10 Reports (`reports.html?r=`)
Each report has a filter bar, a DataTable, Excel export and Print, and summary totals in the footer.

| `r=` | Report | Contents |
|---|---|---|
| `due` | Due List | Filters: class, section, component, month range, minimum due |
| `outstanding` | Total Outstanding | KPI cards, class-wise and component-wise tables, and a chart |
| `students` | Student List | Filters: class, section, category, status |
| `coll-student` | Collection: student-wise | Date range and student. Columns: Date, Receipt, Items, Amount, Channel, By |
| `coll-class` | Collection: class-wise | Columns: Class, Students, Payable, Collected, Due, Collection % |
| `channel` | Channel / Daily summary | Cash vs Bank vs bKash vs Nagad vs Card, with a chart |
| `waiver` | Waiver Report | Date, receipt, student, fee head, period, reason, details, by, amount. Filter by reason |
| `promotion` | Promotion Report | Promoted vs blocked, and overrides with their reasons |

| `expense` | Expenditure Report | Date range and category. A by-category doughnut chart and a summary table |
| `salary` | Salary Report | Month range and designation. Months paid, basic, bonus, deduction, net, and unpaid months |
| `income-expense` | Income vs Expense | Month-wise fee income against salary and other expense, with the surplus or deficit and a chart |
| `att-student` | Student Attendance | Date range, class and section. Person-wise or date-wise, attendance % (below 75% in red) |
| `att-staff` | Staff Attendance | Date range and designation. Person-wise (with average in-time) or date-wise |

### 8.10.1 Staff, Salary, Expenditure, Attendance, Users (`assets/js/hr.js`)
- **Staff** (`staff.html`):
  - Fields: ID `EMP-001`, name, designation (Teacher, Accountant, Manager, Peon, Guard, Other, plus **+ New**), subject (teachers only), phone, email, joining date, status and address.
  - `salaries[] = {amount, effective, note}`. **Revise salary** adds a revision with an effective date.
  - The salary of a month is the revision in effect on the month's last day (`salaryForMonth`).
- **Salary Payment** (`salary.html`):
  - Choose the month, then per staff: salary (with its effective date), bonus, deduction, note and net.
  - **Pay Selected** takes a date, channel and voucher, and saves `salaryPayments`. **Each payment also adds an Expenditure entry** (category Salary, `auto: true`, linked by `expenseId` / `salaryId`).
  - Paid rows show a printable payslip.
- **Expenditure** (`expenses.html`):
  - The form takes a date (not in the future), category, a whole-taka amount, remarks (required), channel and voucher. Quick chips include "Cha · ৳50".
  - Filters: date range, category, and Manual / Auto. Manual rows can be edited or deleted. Auto salary rows are locked and link to Salary Payment.
  - Categories can be added with **+ New**.
- **Student Attendance** (`attendance-student.html`):
  - One sheet per date + class + section, with statuses P / A / L / V.
  - **All present / All absent**, live counts, and this-month % per student. Shows "Taken by … at …".
  - Off days (Friday, Saturday and holidays) are blocked. Teachers see only their assigned classes.
- **Staff Attendance** (`attendance-staff.html`): one sheet per date, status plus in-time (after 08:00 sets Late).
- **Users & Access** (`users.html`):
  - Fields: link to staff, name, username, password, role (Admin / Manager / Accountant / Teacher / Custom templates), and Active.
  - A **menu checklist grouped by sidebar section**, plus classes for attendance when Student Attendance is ticked.
  - Rules: at least one active Admin must remain, and you cannot remove your own Users & Access menu.
  - **Sign in as** (demo).

### 8.10.2 Holiday Calendar & Teacher Portal
- **Holiday Calendar** (`admin/holidays.html`):
  - A month grid (Sat–Fri). Click a date to add, edit or remove a holiday; a "To" date adds a range and skips Fridays and Saturdays.
  - Fields: title and type (Govt. holiday, Religious, School vacation, Exam break, Other). The year list is grouped, and can be exported.
  - Stored in `holidays_v2`. `S.isOffDay(d)` = weekend or holiday, and blocks student and staff attendance. `S.offReason(d)` gives the label.
- **Teacher Portal** (`teacher/`, top navbar like the student portal):
  - `SMS.login` sends the Teacher role there. A teacher who opens an admin page is redirected to the portal.
  - **Dashboard:** a **Give My Attendance** button (`S.markStaff(today, staffId, P|L, time, self)`, Late after 08:00), KPIs, today's status for my class, my month calendar and upcoming holidays.
  - **Class Attendance:** the same sheet as the admin page, limited to `S.teacherClasses(user)` (Staff → Class Teacher of, plus the user's extra classes).
  - **My Class:** the student list with today's status and the month %, plus a student view with an attendance calendar.
  - **Holidays:** read-only.
  - **My Profile:** own details only, an attendance calendar with month navigation, salary payments with payslips, and change password.
- Admin keeps full access: any class, any teacher's attendance, and holiday editing.
- Modals are moved under `<body>` at start-up, so the animated `.content` wrapper cannot trap them under the backdrop. This fixed the Payslip modal not showing.

### 8.10.3 Void / Unpay (Admin only)
- `App.voidDialog()` asks for a reason (`S.VOID_REASONS`, with a note required for Other). Every reversal is written to `S.voidLog` (`void_log`), and the report is `reports.html?r=void`.
- **Fee receipt:**
  - `S.voidReceipt(no)` stores the void in `receipt_voids`. The receipt leaves `S.receipts`, so ledgers, collections, dashboards and reports drop it, but it stays in `S.allReceipts`, and its dues return.
  - `receipt.html` shows a red **VOID** stamp and a note saying who voided it and why. The Void button appears only for a signed-in Admin.
  - Receipt numbers come from `allReceipts`, so a number is never reused.
- **Salary:** `S.unpaySalary(id)` removes the payment and its auto expense; seeded payments are tracked in `salary_void`.
- **Expense:** `S.voidExpense(id)` works only for manual entries; salary expenses are reversed through Unpay.

### 8.10.4 Exam & Result (`assets/js/exam.js`, menu section "Exam & Result")
- **Data:**
  - `exam_subjects` holds a class → [{code, name}] list, seeded: Play–KG Bangla/English/Math/Drawing; Class 1–2 + Religion; Class 3–5 + Science/Social Science; Class 6–10 + ICT.
  - `exam_terms` holds [{id, name, date, status Open|Closed, published, classes[] (empty = all)}], seeded 1st Term, 2nd Term (Half-yearly), Annual Exam.
  - `exam_full` holds term|class|subject → {full, pass} (default 100/33, or 50/17 for Play–KG; full 0 = not examined).
  - `subject_teachers` holds class|subject → staffId.
  - `exam_marks` holds term|class|subject → {marks:{sid: number|'AB'}, by, at}; the closed terms are seeded.
- **Grading (BD GPA-5):** 80 A+ 5 · 70 A 4 · 60 A- 3.5 · 50 B 3 · 40 C 2 · 33 D 1 · else F 0.
  - Marks below the pass mark, or AB, count as F, and any F makes GPA 0 / Failed.
  - A missing mark makes the result Incomplete (Pending).
  - Merit position is by GPA, then total marks, for both class and section.
- **exam-setup.html:** tabs Subjects & Teachers (class list + subject table with teacher select, add/rename/reorder/remove, copy to classes) | Exam Terms (add/edit/delete, Open/Closed and Published switches, entry progress) | Full Marks (term + class grid, set-all, save & copy) | Teacher-wise overview.
- **marks-entry.html (admin)** and **teacher/marks.html (Teacher Portal):**
  - Term/class/subject/section filters, a roster with mark inputs (number ≤ full, or AB), and live grade and result.
  - KPIs: full/pass, entered, passed, average. Also: Mark blanks absent, an unsaved-changes guard, and Excel export.
  - `S.canEnterMarks(cls, code)`: Admin, Manager or any user with the marks-entry menu; a teacher only for subjects tagged to them, and only while the term is Open.
- **results.html:**
  - Tabulation by term/class/section with filters and search; marks and grade per subject, total, %, GPA, grade, positions and status. The top 3 get a trophy.
  - KPIs: students, pass rate, A+, 1st position. Also a subject-wise summary and a pending-sheet alert with teacher names.
  - Export, print tabulation and print all result cards.
- **result-card.html** (`?term=&sid=` or `?term=&cls=&sec=`, term `ALL` = combined progress report):
  - An A4 card with logo header, student info, class teacher, subject table (full, pass, obtained, letter grade, GP), and totals.
  - Below that: a GPA / grade / result / position boxes row, remarks, grading scale and three signature lines.
  - Class mode prints one card per page.
- Card markup is shared: `App.resultCard(termId, result)` and `App.progressCard(student, onlyFn)` in app.js.
- **student/results.html (My Results):** published terms only, as tiles (GPA, grade, position, status) plus a Progress Report tile; the selected card prints / saves as PDF. Unpublished terms show "Not published". The student dashboard shows a Latest result banner.

### 8.11 Settings
- **School Profile:** name, short name, logo, address, phone, email and the receipt footer.
- Also: Academic Years, Classes & Sections, Categories, Payment Channels and Admin Users.

---

## 9. STUDENT PANEL (top navbar, mobile-first)
1. **Dashboard:**
   - A welcome card with the photo, name, ID and class.
   - Cards for **Total Payable, Total Paid and Current Due**.
   - A **Next due** alert.
   - Recent payments.
2. **My Fees:** the ledger by month and component. Columns: Period, Component, Amount, Paid, Due, Status. Filter by year and status.
3. **Payment History:**
   - Columns: Date, Receipt No, Components, Amount, **Payment Channel** (icon and label), Reference.
   - A View/Print Receipt button.
4. **Profile:** read-only details and a change-password form.

---

## 10. File Structure
```
/index.html                 login (Admin / Student)
/receipt.html               printable money receipt (?no=)
/admin/dashboard.html
/admin/students.html
/admin/student-form.html    add/edit (?id=)
/admin/student-profile.html (?id=)
/admin/components.html
/admin/fee-config.html      tabs: Class-wise Default | Class + Category | By Category | Effective Preview
/admin/payable-months.html
/admin/adhoc-upload.html
/admin/collection.html      (?id=)
/admin/promotion.html
/admin/reports.html         (?r=due|outstanding|students|coll-student|coll-class|channel|waiver|promotion|expense|salary|income-expense|att-student|att-staff)
/admin/staff.html, salary.html, expenses.html, attendance-student.html, attendance-staff.html, users.html, holidays.html
/admin/exam-setup.html, marks-entry.html, results.html, result-card.html
/teacher/dashboard.html, attendance.html, students.html, marks.html, holidays.html, profile.html
/admin/settings.html
/student/dashboard.html, fees.html, payments.html, results.html, profile.html
/assets/css/style.css
/assets/js/data.js          dummy data, fee rules, resolution engine, ledger, persistence
/assets/js/hr.js            staff, salary, expenditure, attendance, users & menu permissions (extends SMS)
/assets/js/exam.js          subjects, terms, full marks, subject teachers, marks, GPA & positions (extends SMS)
/assets/js/app.js           helpers, layout renderers, DataTables/Select2/export utilities
/README.md                  how to run, logins, feature notes
```

## 11. Acceptance Checklist
- [ ] Every page opens from `file://` with **no console errors**.
- [ ] The school name "Olympious High School" and the "OH" logo appear on the login page, the sidebar, page titles, receipts and printed reports.
- [ ] Changing a fee in Fee Config updates the Effective Preview, the student ledgers, the collection screen and the reports.
- [ ] The Exam Fee shows different amounts for Jan, Jun and Nov in the ledger and on the student's fee structure.
- [ ] A Class + Category override beats a Category rule, and a Category rule beats the Class Default. A student override beats all of them.
- [ ] Collecting cash, including a partial payment, creates a receipt, lowers the due and appears in the reports and the student panel with the right channel.
- [ ] An adhoc Excel template downloads, and an upload validates its rows and posts the charges.
- [ ] A student with a due cannot be promoted without an admin override and a reason.
- [ ] "Reset demo data" restores the seeded state.
- [ ] Code is clean, indented and commented.
