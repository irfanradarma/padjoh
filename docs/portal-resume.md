# Tugas 2 — Resume CISA Domain 1–3

Portal frontend: repository `../Audit SI`; backend: Supabase project linked to this journal checkout. No React routes or other journal modules were changed.

Assignment ID `61220000-0000-4000-8000-000000000002`, slug `cisa-domain-1-3-resume`, kind `resume`, individual, classes `7-Sisfo-2` and `7-Sisfo-4`. Deadline `2027-01-01T16:59:59.999Z` (1 January 2027, 23.59 WIB), extended by migration `20261220014000_extend_portal_resume_deadline.sql`. Outline: the 125 subtopics in the supplied CISA Review Manual 27th Edition (2019), matching the reviewed prototype.

Students open Login → Tugas → Tugas 2 → Kerjakan resume. The reviewed editor is embedded in the portal page, with Excel download/import, formatting, images and per-domain compiled preview. No Submit button. The last server-acknowledged version before the deadline is the submission. Server authorization/deadline checks, not the browser clock, decide acceptance. After deadline the saved version remains readable. The quiz module is not included.

## Persistence and authorization

- `portal_resume_documents` holds one account-bound resume per assignment; `portal_resume_images` holds private image data, collectively limited to 3,000,000 bytes per student, 1,000,000 per image. Image bytes are transmitted only when new, not with every autosave. No public Storage bucket/URLs are used.
- The parent portal retains the authenticated Supabase session. Same-origin, source-checked iframe messages ask it to load/save; no auth token is passed into the iframe or exported backups.
- `portal_resume_load` resolves account/NPM/class through verified Auth identity and whitelist. Students can read only their own document. Admin can read class-eligible students through the guarded RPC; all direct table access by anon/authenticated is revoked.
- Edge Function `portal-resume` authenticates with `auth.getUser()`, strips active HTML and unsupported styles, validates known subtopics, and counts up to 1,000 Unicode graphemes per subtopic. The editor uses the same deterministic text/newline convention. PNG/JPEG/WebP signature/real byte lengths are checked, never the browser's claimed sizes.
- The service-only save RPC checks eligibility again, locks per document, checks revision/deadline and applies document/image changes atomically. Overquota/invalid images roll back the entire save. Deleted references free image quota. Mutation IDs make a retry idempotent, including when the first acknowledgement was lost near deadline. A stale revision freezes editing and asks for backup/reload instead of silently overwriting another tab.
- Browser-local caches are keyed by assignment and student UUID. They help recover unsynchronized work but never count as official submissions. The UI distinguishes server confirmation from local storage and warns before unloading/refreshing unsynchronized work.

Admin: Tugas 2 → Progres & pengaturan. Filter class, see the complete roster (including unregistered/not-started students), filled/125, last server save, and open a read-only resume. Existing task settings control publication/deadline. Tugas 1 and its team workflows use their original implementation.

## Deployment and verification

Migrations: `20261220010000_portal_cisa_resume.sql`, `20261220011000_portal_cisa_resume_outline.sql`, and `20261220012000_portal_resume_report_guard.sql`. The last excludes resume tasks from the legacy PDF-only Storage route. Assignment is initially unpublished. `scripts/operations/build-portal-resume-seed.py` regenerates the outline-only migration. Due to legacy migrations already applied outside history, this rollout applies only these new SQL files and records their versions explicitly; do not blindly reapply older migrations.

Deploy only `portal-resume` using the linked Supabase CLI (`--no-verify-jwt --use-api`; the handler itself verifies the user JWT). Never deploy all functions or change unrelated secrets. Publish the assignment only after frontend and server tests pass.

Publication: `20261220013000_publish_portal_resume.sql`, applied after the actual live browser workflow passed. Live portal commit `3a8cf50`; GitHub Pages deployment succeeded and published frontend content was verified against the checkout (normalizing Git line endings for generated HTML). The real browser test confirmed login, task accordion, image rendering, deadline read-only, and browser-to-Edge-to-database autosave. All temporary QA data was removed.

- `node tests/browser/test-portal-resume.cjs`: account isolation, lost-ack retry with concurrent edits, server-backed Excel import, deadline, admin class/progress/read-only, mobile.
- `npm run test:assignments`: existing report/team regression tests.
- `node --dns-result-order=ipv4first tests/integration/test-portal-resume-live.mjs --allow-fixtures`: actual Auth/Edge/DB, sanitization, ownership, class isolation, quotas/atomic rollback, admin, conflicts, deadline and idempotence. Creates and removes only temporary QA records; no real student submission is changed.
- Add `--ui` after frontend deployment to verify actual live browser login, iframe, images and autosave with the same temporary QA records. Optional `PORTAL_RESUME_LIVE_URL` selects the portal origin.
