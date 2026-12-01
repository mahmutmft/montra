# Montra

**Your money, on autopilot.**

Montra is a personal financial management application focused on reliable automation and accurate financial records. It reports primarily in MKD, supports EUR and USD, and uses the Europe/Skopje timezone. ChatGPT will provide the conversational interface through Montra MCP tools; the application will not contain an embedded chatbot.

## Project status

Phase 0 planning is prepared for review. Application implementation has not started; the technology stack and database schema are not finalized. Supabase is being evaluated for PostgreSQL, authentication and scheduling alongside documented alternatives.

- [Phase 0 review summary](docs/phase-0/REVIEW_SUMMARY.md)
- [All planning documents](docs/phase-0/README.md)
- [Proposed GitHub backlog — 26 issue drafts](docs/phase-0/BACKLOG.md)
- [Project context](docs/PROJECT_CONTEXT.md)

## Development workflow

Follow [AGENTS.md](AGENTS.md), [CONTRIBUTING.md](CONTRIBUTING.md) and the [setup checklist](docs/SETUP_CHECKLIST.md). Use focused issue-linked branches and PRs for approved implementation, document real validation results and security risks, and preserve financial integrity.

The current default branch is `master`. Remaining template configuration changes are documented in the [template review](docs/phase-0/TEMPLATE_REVIEW.md). Build, lint and application test commands do not exist yet; repository hygiene and scanner checks are not application validation.

Live issue creation, configuration changes, dependency installation and application work remain subject to owner approval. No financial data or credentials belong in public issues, fixtures or commits.
