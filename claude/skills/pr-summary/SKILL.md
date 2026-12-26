---
name: pr-summary
description: Prints a short, formatted summary of the pull requests just opened, one line per repo, ready to share for review. Use after creating one or more PRs, or when the user asks for a "pr summary". pr-merge finds the PRs it merges from this summary.
---

# PR summary

Print this in the chat, one line per repo that got a PR:

```
**[NNN] <ticket name>**, ready to review:

- **<engine repo>**: <engine PR link>
- **<test-suite repo>**: <test-suite PR link>
- **<host repo>**: <host PR link>

<single line summary of what the PRs deliver>
```

- **Order:** submodule PRs first, the host repo last. Leave out any repo without a PR.
- **One repo:** keep the same layout, with one bullet.
- **No ticket:** leave out `[NNN]` and use the PR title.
- **Promotion PR** (`support-staging` to `staging`, `staging` to `main`, `support` to `main`): its title replaces `[NNN] <ticket name>`.
- **Links are bare URLs,** never `[text](url)`.
- **Find the PRs** in this conversation. If there are none, use the current branch's: `gh pr view --json url,title,state,isDraft`. Never guess a link.
- **Draft, closed or merged PR:** say so on its line.
- **Esana support worktree** (a `.esana/` folder at its top): `esana support ready` prints the summary, so print none here.

**Slack:** print in the chat only. Post it to Slack only when the user asks, or when the repo's own `CLAUDE.md` says to.
