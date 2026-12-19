# Working rules for this repository

This repository is **public**. It holds several projects, each in `projects/<project>/` with its own
`CLAUDE.md`, and small exercises in `exercises/`. The rules below hold for all of them; a project's own
`CLAUDE.md` adds to them.

The owner is learning by doing: explain what each step does and why, and give Setup click-paths as
instructions instead of doing them silently.

## How we work

- **Standing permission (given by the owner on 2026-12-19): Claude works on its own in this
  repository and does not ask for a "yes".** Covered: editing, committing and pushing to the default
  branch (after `git fetch` and a fast-forward); deploys, data writes, Apex runs, permission set
  assignments, creating and changing users and settings in the projects' own orgs; publishing,
  activating, previewing and testing agents; deploying and changing the projects' own AWS stacks and
  parameters; test messages to the projects' own bots and apps (Telegram, Slack and the like) during a
  live test; installing project dependencies.
- Choices: take the sensible default, say which and why in the reply, and record it in the project's
  decisions log. Ask only when a choice changes the direction of the work or costs money. Work in small
  phases and still report after each one, so the owner can follow and learn.
- Still left to the owner, also with this permission: entering passwords, tokens and secrets; OAuth
  "Allow", terms, sign-ups and CAPTCHAs; anything that costs money; force-pushing or rewriting history;
  deleting a repository, branch, tag or release on the host, an org, or a whole AWS stack; changing
  Claude's own permission settings and hooks. Deleting records other than this session's own test data
  is announced first, with what and how many.
- Retrieves and read-only checks (`sf project deploy validate`, queries, describes) were always allowed.
- Before any step that depends on a feature, verify the feature exists in the org (Developer Edition
  limits are small).
- If unsure about anything in Salesforce, especially Agentforce and Data Cloud (metadata type names,
  limits, behaviour), check the Salesforce documentation. Do not guess; these features change quickly.
- Run `sf` from the project's folder, where its `sfdx-project.json` is. The Salesforce CLI needs
  Node 22 or later.

## Commits and pull requests

- Small commits, Conventional Commits, in English.
- **No** `Co-Authored-By`, `Claude-Session`, or any other mention of AI in commits or pull requests.
- A change stays inside one project or `exercises/` unless it is about the repository itself.

## Data and language

- No secrets, tokens, Salesforce usernames, org IDs or org URLs anywhere in the repository: it is
  public. The repository's own GitHub path (`owner/Practice`) is public already and may be named, as
  the kit's `REPO_PATH` does.
- All companies, people and data are invented.
- Code, comments and documents in the repository are in English. Talk to the owner in Ukrainian.

## Base

New projects are created from the owner's Salesforce delivery kit (a private repository, copied in by
its `init.sh`), with its practice profile: the project's `CLAUDE.md`, its `docs/rules.md` and the kit's
tooling come with it. Improvements found here are offered back to the kit in project-neutral form.
