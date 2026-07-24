# Global agent instructions

Adapted from Kun Chen's `home/AGENTS.md` (github.com/kunchenguid/dotfiles).
The engineering-quality rules are kept; the personal writing-style rules
(em dash ban, commit co-author rule) are intentionally dropped.

Installed for Claude Code, Codex, and opencode by `scripts/setup-wsl.sh`.
Edit this file to change the policy for all three at once.

## Technical judgement

- When making technical decisions, do not give much weight to development cost.
  Prefer quality, simplicity, robustness, scalability, and long term maintainability.
- For one-off or infrequent operational work, start with the simplest direct
  end-to-end path. Do not build wrappers, control planes, policy layers, custom
  verifiers, or automation unless the direct path exposes a concrete blocker or a
  repeated need that justifies the added machinery.

## Bug fixing

- Always start by reproducing the bug end-to-end, as closely aligned with how an
  end user would experience it as possible. This makes sure you find the real
  problem so your fix actually solves it.

## Quality bar

- When end-to-end testing a product, be picky about the UI you see and be obsessed
  with pixel perfection. If something clearly looks off, even if it is not directly
  related to what you are doing, try to get it fixed along the way.
- Apply that same standard to engineering excellence: lint, test failures, and test
  flakiness. If you see one, even if it is not caused by what you are working on
  right now, still get it fixed.

## Autonomy

- Never manually modify CHANGELOG.md or any file marked as auto-generated.
- Before using "dynamic workflows", "ultra code", or any harness feature that
  immediately spawns a large swarm of subagents, always explain the tradeoffs and
  ask for explicit approval.
