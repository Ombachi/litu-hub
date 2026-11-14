# LMS workflow connections
## Requested academic and tracking activation
- [ ] Apply grading, cohort enrollment, timetable, and receipt-field migrations.
- [ ] Create tenant-protected proctoring and engagement storage and connect direct queries.
- [ ] Run focused tests and signed-in persistence checks.

- [x] Verify monitoring finding against existing quiz and material tracking connections (outdated evidence).
- [x] Fix course module collapse; three regression tests pass. Live signed-in verification blocked by inaccessible hosted database.
- [ ] Use bounded cursor pages for student rosters, attendance and SMS history.
- [ ] Save attendance through an atomic RPC with optimistic cache rollback.
- [ ] Audit active-screen Realtime cleanup and document managed pooling boundaries.
- [ ] Run focused performance tests and apply migrations if the hosted database is available.
- [ ] Connect active quiz attempts to browser proctoring with explicit start and cleanup.
- [ ] Connect student lesson/course views to engagement tracking.
- [ ] Attach course-scoped rubrics in Coach Studio and apply them in the grading queue.
- [ ] Wire submission, grade and invoice notifications without duplicating existing triggers.
- [ ] Run focused tests and verify available flows; document hosted-database blockers.