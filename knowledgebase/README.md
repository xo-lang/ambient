# Ambient knowledgebase

What a person or an agent working on Ambient needs to know that the code
does not say at a glance.

One topic per file, named so a search by filename finds it: lowercase words
joined by dashes, the area first (`runtime-...`, `stdio-...`). Every file
has a line in its folder's `README.md`.

| Folder | Holds |
| --- | --- |
| [designs/](designs/README.md) | How a feature is or will be built: the shape, the reasons, the alternatives turned down. Each has a `Status:` line. |
| [gotchas/](gotchas/README.md) | A surprise that cost more than one attempt: symptom, cause, fix, and `Observed` or `Anticipated`. |
| [infrastructure/](infrastructure/README.md) | How things are built, tested and released today. Facts that go stale carry `Last verified: YYYY-MM-DD`. |

Rules:

- Update the knowledgebase in the same change as the work it describes.
- Name the source of each fact: a file and function, a commit, or a test.
  Say "unverified" when there is none.
- Absolute dates (2026-12-22), never "yesterday" or "last week".
- Nothing private: this repository is public.
