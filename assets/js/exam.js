/* =========================================================================
   SMS – Exams & results: class-wise subjects, exam terms, full marks,
   subject teachers, mark sheets, GPA / grade / merit position.
   Extends window.SMS (after data.js and hr.js).
   ========================================================================= */
(function (w) {
  'use strict';
  const S = w.SMS;
  const { store, classes, YEAR, sum } = S;

  /* ---------- subjects (class-wise) ---------- */
  const SUBJ = { BAN: 'Bangla', ENG: 'English', MAT: 'Mathematics', DRW: 'Drawing', REL: 'Religion', SCI: 'Science', SOC: 'Social Science', ICT: 'ICT' };
  const seedSubjects = cls => {
    const i = classes.indexOf(cls);
    const codes = i <= 2 ? ['BAN', 'ENG', 'MAT', 'DRW'] : i <= 4 ? ['BAN', 'ENG', 'MAT', 'REL'] : i <= 7 ? ['BAN', 'ENG', 'MAT', 'SCI', 'SOC', 'REL'] : ['BAN', 'ENG', 'MAT', 'SCI', 'SOC', 'ICT', 'REL'];
    return codes.map(c => ({ code: c, name: SUBJ[c] }));
  };
  const subjects = store.get('exam_subjects', null) || {};
  classes.forEach(c => { if (!subjects[c]) subjects[c] = seedSubjects(c); });
  const examSubjects = cls => subjects[cls] || [];
  const subjectName = (cls, code) => (examSubjects(cls).find(s => s.code === code) || {}).name || code;
  function saveSubjects(cls, list) { subjects[cls] = list; store.set('exam_subjects', subjects); }
  /** Unique short code for a new subject name in a class. */
  function subjectCode(cls, name) {
    const base = name.replace(/[^A-Za-z]/g, '').toUpperCase().slice(0, 3) || 'SUB';
    let code = base, n = 2;
    while (examSubjects(cls).some(s => s.code === code)) code = base.slice(0, 2) + n++;
    return code;
  }

  /* ---------- exam terms ---------- */
  const terms = store.get('exam_terms', null) || [
    { id: 'T1', name: '1st Term', date: `${YEAR}-04-20`, status: 'Closed', published: true, classes: [] },
    { id: 'T2', name: '2nd Term (Half-yearly)', date: `${YEAR}-08-10`, status: 'Closed', published: true, classes: [] },
    { id: 'T3', name: 'Annual Exam', date: `${YEAR}-11-25`, status: 'Open', published: false, classes: [] }
  ];
  const saveTerms = () => store.set('exam_terms', terms);
  const findTerm = id => terms.find(t => t.id === id);
  const termFor = (t, cls) => !t.classes || !t.classes.length || t.classes.includes(cls);
  const termsOf = cls => terms.filter(t => termFor(t, cls));
  const nextTermId = () => 'T' + (Math.max(0, ...terms.map(t => +t.id.slice(1) || 0)) + 1);

  /* ---------- full marks: term + class + subject ---------- */
  const fullCfg = store.get('exam_full', {});
  const defFull = cls => classes.indexOf(cls) <= 2 ? 50 : 100;
  function fullMark(termId, cls, code) {
    const v = fullCfg[`${termId}|${cls}|${code}`];
    if (v) return v;
    const f = defFull(cls);
    return { full: f, pass: Math.round(f * 0.33) };
  }
  function setFullMark(termId, cls, code, full, pass) {
    fullCfg[`${termId}|${cls}|${code}`] = { full: +full, pass: +pass };
    store.set('exam_full', fullCfg);
  }
  /** A subject is examined in a term unless its full mark is set to 0. */
  const examined = (termId, cls, code) => fullMark(termId, cls, code).full > 0;

  /* ---------- subject teachers ---------- */
  const SUBJ_TEACHER = { BAN: 'EMP-001', MAT: 'EMP-002', ENG: 'EMP-003', SCI: 'EMP-004', SOC: 'EMP-005', ICT: 'EMP-006', REL: 'EMP-007', DRW: 'EMP-008' };
  const teacherMap = store.get('subject_teachers', null) || (() => {
    const m = {};
    classes.forEach(c => examSubjects(c).forEach(s => { if (SUBJ_TEACHER[s.code]) m[`${c}|${s.code}`] = SUBJ_TEACHER[s.code]; }));
    return m;
  })();
  const subjectTeacher = (cls, code) => teacherMap[`${cls}|${code}`] || '';
  function setSubjectTeacher(cls, code, staffId) {
    if (staffId) teacherMap[`${cls}|${code}`] = staffId; else delete teacherMap[`${cls}|${code}`];
    store.set('subject_teachers', teacherMap);
  }
  /** Subjects tagged to a teacher: [{ cls, code, name }]. */
  const teacherSubjects = staffId => [].concat(...classes.map(c => examSubjects(c).filter(s => subjectTeacher(c, s.code) === staffId).map(s => ({ cls: c, code: s.code, name: s.name }))));
  /** Can this user enter marks for a class subject? Admin / Manager always; a teacher only for their tagged subjects. */
  function canEnterMarks(cls, code, u) {
    u = u || S.currentUser();
    if (u.role === 'Admin' || (u.role !== 'Teacher' && S.can('marks-entry', u))) return true;
    return !!u.staffId && subjectTeacher(cls, code) === u.staffId;
  }

  /* ---------- mark sheets ---------- */
  const sheets = store.get('exam_marks', {});
  const roster = cls => S.students.filter(s => s.cls === cls && S.isActive(s) && S.sessionOf(s) === YEAR).sort((a, b) => a.section.localeCompare(b.section) || a.roll - b.roll);
  const h = str => { let x = 2166136261; for (let i = 0; i < str.length; i++) { x ^= str.charCodeAt(i); x = Math.imul(x, 16777619) >>> 0; } x ^= x >>> 13; x = Math.imul(x, 0x5bd1e995) >>> 0; return (x ^ (x >>> 15)) >>> 0; };
  const SEEDED_TERMS = ['T1', 'T2'];
  function seedMark(termId, cls, code, sid) {
    const ability = 42 + h(sid) % 50;                         // each student has a steady level
    const noise = (h(code + '|' + termId + '|' + sid + code) % 31) - 15;
    if (h(sid + termId + code + 'ab') % 60 === 0) return 'AB';
    const pct = Math.max(18, Math.min(99, ability + noise));
    return Math.round(fullMark(termId, cls, code).full * pct / 100);
  }
  /** Marks of a class subject in a term: { marks: { sid: number | 'AB' }, by, at } or null if not entered. */
  function markSheet(termId, cls, code) {
    const k = `${termId}|${cls}|${code}`;
    if (sheets[k]) return sheets[k];
    if (!SEEDED_TERMS.includes(termId) || !findTerm(termId) || !examined(termId, cls, code)) return null;
    const marks = {};
    roster(cls).forEach(s => { marks[s.id] = seedMark(termId, cls, code, s.id); });
    const t = S.findStaff(subjectTeacher(cls, code));
    return { marks, by: t ? t.name : 'Teacher', at: findTerm(termId).date + 'T15:00', seeded: true };
  }
  function saveMarkSheet(termId, cls, code, marks) {
    const old = markSheet(termId, cls, code);
    sheets[`${termId}|${cls}|${code}`] = { marks: Object.assign({}, old && old.marks, marks), by: S.currentUserName(), at: S.TODAY_ISO + 'T' + new Date().toTimeString().slice(0, 5) };
    store.set('exam_marks', sheets);
  }
  /** How many students of the class have marks in this subject. */
  function sheetProgress(termId, cls, code) {
    const r = roster(cls), sh = markSheet(termId, cls, code);
    const done = sh ? r.filter(s => sh.marks[s.id] !== undefined && sh.marks[s.id] !== '').length : 0;
    return { done, total: r.length };
  }

  /* ---------- grading (Bangladesh GPA 5 scale) ---------- */
  const GRADES = [[80, 'A+', 5], [70, 'A', 4], [60, 'A-', 3.5], [50, 'B', 3], [40, 'C', 2], [33, 'D', 1], [0, 'F', 0]];
  const gradeOf = pct => { const g = GRADES.find(x => pct >= x[0]); return { grade: g[1], gp: g[2] }; };
  const gradeOfGpa = gpa => gpa >= 5 ? 'A+' : gpa >= 4 ? 'A' : gpa >= 3.5 ? 'A-' : gpa >= 3 ? 'B' : gpa >= 2 ? 'C' : gpa >= 1 ? 'D' : 'F';
  /** Result of one student in one term. */
  function studentResult(termId, s) {
    const subs = examSubjects(s.cls).filter(x => examined(termId, s.cls, x.code));
    const lines = subs.map(x => {
      const fm = fullMark(termId, s.cls, x.code), sh = markSheet(termId, s.cls, x.code), v = sh ? sh.marks[s.id] : undefined;
      if (v === undefined || v === '') return { code: x.code, name: x.name, full: fm.full, pass: fm.pass, obtained: null, grade: '', gp: null };
      if (v === 'AB') return { code: x.code, name: x.name, full: fm.full, pass: fm.pass, obtained: 'AB', grade: 'F', gp: 0, pct: 0 };
      const pct = v / fm.full * 100, g = v < fm.pass ? { grade: 'F', gp: 0 } : gradeOf(pct);
      return { code: x.code, name: x.name, full: fm.full, pass: fm.pass, obtained: +v, pct, grade: g.grade, gp: g.gp };
    });
    const pending = lines.filter(l => l.obtained === null).length, fails = lines.filter(l => l.grade === 'F').length;
    const total = sum(lines, l => typeof l.obtained === 'number' ? l.obtained : 0), full = sum(lines, l => l.full);
    const gpa = pending || !lines.length ? null : fails ? 0 : Math.round(sum(lines, l => l.gp) / lines.length * 100) / 100;
    return { s, lines, total, full, pct: full ? total / full * 100 : 0, pending, fails, gpa, grade: gpa === null ? '' : gradeOfGpa(gpa), status: pending ? 'Incomplete' : fails ? 'Failed' : 'Passed' };
  }
  /** Results of a class (optionally one section) with merit positions (by GPA, then total marks). */
  function classResults(termId, cls, sec) {
    const list = roster(cls).map(s => studentResult(termId, s));
    const rank = arr => arr.filter(r => r.gpa !== null).sort((a, b) => b.gpa - a.gpa || b.total - a.total).forEach((r, i, a) => { r._p = i && a[i - 1].gpa === r.gpa && a[i - 1].total === r.total ? a[i - 1]._p : i + 1; });
    rank(list); list.forEach(r => { r.classPos = r._p || null; delete r._p; });
    S.sections.forEach(x => { const part = list.filter(r => r.s.section === x); rank(part); part.forEach(r => { r.secPos = r._p || null; delete r._p; }); });
    return list.filter(r => !sec || r.s.section === sec);
  }

  Object.assign(S, {
    SUBJ, examSubjects, subjectName, saveSubjects, subjectCode,
    terms, saveTerms, findTerm, termsOf, termFor, nextTermId,
    fullMark, setFullMark, examined, subjectTeacher, setSubjectTeacher, teacherSubjects, canEnterMarks,
    examRoster: roster, markSheet, saveMarkSheet, sheetProgress, GRADES, gradeOf, gradeOfGpa, studentResult, classResults
  });
})(window);
