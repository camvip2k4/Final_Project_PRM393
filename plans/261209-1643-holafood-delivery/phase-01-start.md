---
title: "Implementation and verification"
status: in-progress
---
# Implementation and verification
## Tasks
- [x] Source Flutter customer discovery/auth/profile/review/chat workflows.
- [x] Owner/admin management and request/approval flows.
- [x] Independent Supabase schema/RLS/RPC/storage plus Groq/admin invitation functions.
- [x] SQL transaction/authorization regressions on ephemeral PG WASM.
- [x] Flutter analyze/unit/widget tests and emulator Debug smoke.
- [x] Independent review and integration contract repairs.
- [x] Setup/backend/use case/testing docs.
- [x] Resolve Release generated plugin registration and build installable APK (54.9MB, build CLI success).
- [ ] Install and launch Release on Pixel_7; capture evidence (blocked: scout hook build/ access denied).
- [ ] Stop emulator/Gradle processes started by this task.
- [ ] Live Supabase/Groq/OAuth/Storage tests after configuration (blocked).
## Verification and rollback
Use ak host gate, serialize all Flutter commands. No live schema writes without backup. Preserve source web. No release certificate/keys in source. Revert only project-local build change if failing.
