# Rules for this repository

## The repository is public

Everything that reaches GitHub can be read by anyone, for good: files, git history, commit messages, branch names, pull requests, issues, comments and GitHub Actions logs. Deleting something afterwards does not remove it from the history, forks or caches.

Never write any of these into a file, a commit, a pull request, an issue or a workflow log:

- secrets: passwords, tokens, API keys, private keys, `.env` files with real values, connection strings with credentials;
- infrastructure details that only help an attacker: server IP addresses, internal hostnames, SSH user names, VPS names, hosting account identifiers, firewall rules. Use the public domain names, GitHub secrets and variables, or a placeholder;
- personal data: real users' names, email addresses or content, database dumps, backups, logs taken from a server.

Where these values are needed:

- workflows read them from GitHub secrets (`secrets.*`) or variables (`vars.*`);
- servers keep them in files that are not committed, such as `/seeds/.env`;
- documentation says where to find them ("shown in the Infomaniak Manager"), not what they are.

Workflow logs are public too: never print a secret, an environment, a database or user data in a step. Keep failure details on the server, as `deploy/deploy.sh` does.

Public SSH host keys in `deploy/known_hosts` and public domain names are fine.

## What goes in the repository, what goes in `private/`

Repository documentation explains how the system works and the tasks that come back: what runs where, which files matter, how to deploy, restore, rebuild. Keep it short and true for anyone maintaining SEEDS.

One-off guides go in `private/`, a folder git ignores, that exists only on the maintainer's PC: step-by-step setup walkthroughs, checklists with progress, clicks in a provider's interface, the maintainer's own keys and SSH configuration, real addresses and account details. Write them in French. Never move their content into a committed file.

## Security issues

A security weakness described on GitHub is published to everyone before it is fixed.

- Never describe an exploitable weakness in a commit message, branch name, pull request, issue or code comment. Fix it with a neutral message ("fix: check access to project exports"), and explain the details to the maintainer in private.
- Reports from others go through a private GitHub security advisory, not a public issue.
- Before proposing changes, check the diff for anything listed above.

## Commits

The maintainer reviews and commits every change in VS Code's Source Control. Never commit: leave the changes in the working tree and propose a commit message.
