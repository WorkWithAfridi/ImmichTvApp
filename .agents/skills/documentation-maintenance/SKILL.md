---
name: documentation-maintenance
description: Use when adding, restructuring, consolidating, or retiring repository documentation, agent instructions, or skills.
---

# Documentation Maintenance

1. Read root `AGENTS.md`, `docs/AGENTS.md`, and `docs/README.md`.
2. Classify the document as durable project context, architecture decision,
   feature/platform/quality guidance, or externally consumed release/legal
   artifact.
3. Update the existing source of truth before creating a new file. Retire stale
   plans and handoffs after carrying forward decisions or unresolved risks that
   still matter.
4. Keep root agent guidance concise. Put task-specific instructions in scoped
   `AGENTS.md`; put reusable workflows in
   `.agents/skills/<name>/SKILL.md` with valid frontmatter.
5. Update the documentation index and in-repo links after moves. Search for
   stale filenames and run a relative Markdown link check.
6. Keep release and legal claims aligned with current code, platform
   permissions, and release automation. Preserve required external artifacts.
