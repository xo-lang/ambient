# Working on Ambient

Rules for anyone working in this repository, person or agent.

## The knowledgebase (required)

[knowledgebase/](knowledgebase/README.md) holds what the code does not say
at a glance: designs, gotchas and how things run. Look for files on your
area by name before you start, and update them in the same change as the
code:

- **A design choice or a plan:** a file in `knowledgebase/designs/` with a
  `Status:` line (Proposed, Accepted, Built, Superseded by `<file>`).
- **A surprise that cost more than one attempt:** a file in
  `knowledgebase/gotchas/`.
- **A change to how something is built, tested or released:** the file in
  `knowledgebase/infrastructure/`, with its `Last verified` date.
- Every new file gets a line in its folder's `README.md`.

This repository is public: no account ids, tokens, private hostnames, or
details of private projects.
