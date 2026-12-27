# Olympious SMS – Fees Module UI Prototype

Static, clickable UI prototype built with HTML, CSS, Bootstrap 5, and jQuery.

## Run
Open `index.html` in a browser by double-clicking it. You don't need a server or build step. You do need internet access, because the libraries load from CDNs.

- **Admin login:** `admin` / `123456`
- **Student login:** any Student ID, such as `20260904` or `20261302`, with password `123456`

## Structure
```
index.html            Login (Admin / Student toggle)
receipt.html          Printable money receipt (?no=RCP-2026-00001)
admin/                Dashboard, Fee Collection, Students, Bulk Add Students, Promotion,
                      Fee Components, Fee Configuration, Payable Months,
                      Adhoc Upload, Reports (?r=due|outstanding|students|
                      coll-student|coll-class|channel|waiver|promotion), Settings
student/              Dashboard, My Fees, Payment History, Profile
assets/css/style.css  Theme and components
assets/js/data.js     Dummy data and fee engine (fee resolution, ledger, receipts)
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
- Changes such as collections, adhoc uploads, edits, and configuration are saved in the browser's `localStorage`. To clear them, use **Admin menu → Reset demo data**.
- The demo date is fixed at **06 Dec 2026**, in `assets/js/data.js`.
