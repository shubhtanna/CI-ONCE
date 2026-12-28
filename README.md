# CI ONCE

[![ci](https://github.com/shubhtanna/CI-ONCE/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/shubhtanna/CI-ONCE/actions/workflows/ci.yml?query=branch%3Amain)
[![install](https://github.com/shubhtanna/CI-ONCE/actions/workflows/install.yml/badge.svg?branch=main)](https://github.com/shubhtanna/CI-ONCE/actions/workflows/install.yml?query=branch%3Amain)
[![license: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

**Run only the Jest test files your change can affect. Reuse the rest, with proof.**

CI ONCE is a GitHub Action for JavaScript and TypeScript projects that test with Jest. No account, no API key, no config file.

## Quick start

**1. Install the `ci-once` command** (once per computer)

macOS and Linux:

```bash
curl -fsSL https://raw.githubusercontent.com/shubhtanna/CI-ONCE/main/install.sh | sh
```

Windows (PowerShell):

```powershell
irm https://raw.githubusercontent.com/shubhtanna/CI-ONCE/main/install.ps1 | iex
```

**2. Add CI ONCE to a project** (once per project). On macOS and Linux, open a new terminal first.

```bash
cd your-project
ci-once init
```

**3. Commit the workflow change and push.** From then on CI ONCE runs in GitHub Actions on every push and pull request your workflow covers. There is nothing more to run on your computer.

It starts in shadow mode: your full test suite still runs, and a report shows what would have been skipped. You [switch it on](#3-turn-it-on) when you trust it.

> **Status:** pre-release; `v1` is not published yet. Every number on this page comes from a run logged in [`PROGRESS.md`](PROGRESS.md). Estimates are labelled as estimates.

**Contents:** [Why](#why) · [How it works](#how-it-works) · [Get started](#get-started) · [Example workflow](#full-example-workflow) · [The receipt](#the-receipt) · [Safety](#safety-we-tried-to-break-it) · [Inputs](#inputs) · [Outputs](#outputs) · [Limitations](#limitations) · [Troubleshooting](#troubleshooting) · [FAQ](#faq) · [Contributing](#contributing)

## Why

You change one line, and CI reruns every test in the repository. Most of those tests never touched your change. You pay for them in minutes, money and waiting.

CI ONCE runs the tests your change can affect and reuses earlier passing results for the rest. Every reuse is backed by a proof you can download.

How many test files a change affects in our 60-file demo app:

| What changed                    | Test files affected |
| ------------------------------- | ------------------- |
| One feature (`coupons.ts`)      | **5 of 60**         |
| A shared helper (`validate.ts`) | 44 of 60            |
| The lockfile                    | 60 of 60 (safe)     |

In a local trial, the full recorded run of those 60 files took 87.9 s. After a change to `coupons.ts`, `enforce` mode took 11.2 s: it ran 8 files (the affected ones plus a few [spot checks](#safety-we-tried-to-break-it)) and reused 52. This is one trial on one machine; your project will differ.

## How it works

A test file's result is a function of its inputs. CI ONCE records those inputs and checks them again before it reuses anything.

```
 trusted push to main                       pull request
 ────────────────────                       ────────────
 run every test file                        hash the recorded inputs again
 record each file's inputs    ──baseline──▶ all unchanged + passed last time → reuse, with proof
   modules loaded, files read,              anything changed, new or tainted → run
   snapshots, env keys, runtime             unsure                           → run
```

- **Observed, not declared.** The inputs are what each test actually loaded and read during the run. You write no dependency files.
- **Content, not history.** Inputs are compared byte for byte, so an older baseline is still valid for every file whose inputs did not change.
- **When in doubt, it runs the test.** A test that spawns processes, opens network connections or reads outside the repository is never reused.

More: [`docs/HOW-IT-WORKS.md`](docs/HOW-IT-WORKS.md).

## Get started

### 1. Install

You need:

- **On your computer:** macOS, Linux or Windows, with [Node.js](https://nodejs.org) 20 or newer and git. The [GitHub CLI](https://cli.github.com), signed in, is needed only for `--pr` and `--all`.
- **In your project:** Jest, and tests that run in GitHub Actions on Linux runners (`ubuntu-latest`).

After the one-line install from the [quick start](#quick-start), use these commands:

| Command              | What it does                                                                                      |
| -------------------- | ------------------------------------------------------------------------------------------------- |
| `ci-once init`       | Replaces the Jest step in this project's workflows. You review and commit the change.             |
| `ci-once init --pr`  | Does the same and opens a pull request. Needs a clean work tree.                                  |
| `ci-once init --all` | Opens a pull request in every JavaScript or TypeScript repository you can push to that uses Jest. |

| Option                      | What it does                                                         |
| --------------------------- | -------------------------------------------------------------------- |
| `--dry-run`                 | Shows what would change and writes nothing. Try it before `--all`.   |
| `--mode enforce`            | Starts in enforce mode instead of shadow mode.                       |
| `--create`                  | Adds a new workflow even if the project already has other workflows. |
| `--owner <user-or-org>`     | With `--all`: only that owner's repositories.                        |
| `--limit <n>`               | With `--all`: how many repositories to look at (default 200).        |
| `--action <owner/repo@ref>` | Uses another copy or version of the Action.                          |

This is the change `init` makes:

```yaml
# before
- run: npm test

# after
- name: Test (CI ONCE)
  uses: shubhtanna/CI-ONCE@<version>
```

If the project has Jest but no workflow at all, `init` creates `.github/workflows/ci-once.yml`.

**Which version you get.** Until `v1` is released, `init` writes the exact commit that `main` is on, so your CI never changes without you. To move to a newer version later, change the text after `@` in your workflow. The examples on this page use `@main`, which always follows the latest code.

**Update the command:** run the install line again.

**Uninstall the command:** delete the `.ci-once` folder in your home directory, then remove its line from your shell profile (macOS and Linux) or its entry from your user PATH (Windows). To remove CI ONCE from a project, put your old `run:` step back.

#### Test commands it understands

CI ONCE detects Jest, your package manager (npm, yarn or pnpm) and your test command. Common scripts work as they are:

- `jest --coverage --verbose`
- `jest --config ./config/jest.config.ts`
- `cross-env TZ=UTC jest`
- `node --experimental-vm-modules node_modules/jest/bin/jest.js`

If your `test` script also lints or builds (`eslint . && jest`), set `test-command: npx jest` and keep the other steps separate.

### 2. Watch it in shadow mode

The first push to your default branch runs everything and records a baseline. Pull requests are compared with that baseline from then on. Look at the job summary of any run to see the receipt.

The default mode, `shadow`, **changes nothing about your CI result**. It still runs the full suite, and its receipt tells you what it _would_ have reused and whether any of those reuses would have been wrong (an "escape"). After at least 7 days and 20 runs with 0 escapes, the receipt suggests switching on.

### 3. Turn it on

Add `mode: enforce` to the step in your workflow:

```yaml
- uses: shubhtanna/CI-ONCE@main
  with:
    mode: enforce
```

A push to your default branch always runs the full suite and records a fresh baseline, in every mode.

## Full example workflow

```yaml
name: test
on:
  push:
    branches: [main]
  pull_request:
  merge_group:
  schedule:
    - cron: "17 3 * * *" # nightly audit: full run that checks every reuse decision

permissions:
  contents: read
  actions: write # optional: lets CI ONCE prune its old baselines from the Actions cache

concurrency:
  group: test-${{ github.ref }}
  cancel-in-progress: true

jobs:
  test:
    runs-on: ubuntu-latest
    timeout-minutes: 20
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-node@v4
        with: { node-version: 22, cache: npm }
      - run: npm ci
      - uses: shubhtanna/CI-ONCE@main
        with:
          mode: ${{ github.event_name == 'schedule' && 'audit' || 'shadow' }}
```

## The receipt

Every run writes a receipt to the job summary (with `comment: true`, also to the pull request) and uploads a `ci-once-proof` artifact listing every reused file, its fingerprint and the baseline it came from.

These receipts are from [class-validator](https://github.com/typestack/class-validator) (15 test files, 806 tests, test script `jest --coverage --verbose`), run locally with the bundled Action:

```
CI ONCE ✓ shadow: ran all 15 test files · would reuse 15 of 15 test files, escapes 0
Why tests ran: nothing a test depends on changed
```

```
CI ONCE ✓ enforce: ran 13 of 15 test files, reused 2
Why tests ran: src/decorator/string/IsEmail.ts changed (12 files)
Escapes: 0 (1 reused file re-run as a check)
Proof: download the ci-once-proof artifact to check every reuse
```

When it cannot select safely, it says why and runs everything:

```
CI ONCE ran the full suite: no baseline for this environment yet (first run)
```

## Safety: we tried to break it

We injected 61 bugs into a 60-file Jest app, one at a time, and checked whether any failing test fell inside a file CI ONCE would have reused. Details: [`e2e/results/mutation-audit.md`](e2e/results/mutation-audit.md).

| Measure                                                    | Result             |
| ---------------------------------------------------------- | ------------------ |
| Bugs injected (each fails at least one test)               | 61                 |
| Failing tests caught                                       | 475                |
| **Misses** (a failing test in a file it would have reused) | **0**              |
| Test files reused on harmless changes (average)            | 88.0% (31 changes) |

The rules it never relaxes:

- **Trust boundary.** Only a push to the default branch, with every test green, writes a baseline. Pull requests (forks included), merge queues and scheduled runs only read. It never uses `pull_request_target`.
- **Fail safe.** An internal error, a corrupt baseline or an unsupported setup runs your full test command, with `fell-back=true` and the reason. The worst case is today's speed.
- **Spot checks.** In `enforce` mode, 5% of reusable files are rerun. A mismatch invalidates the baseline and runs everything.
- **Flaky tests.** On trusted runs a failed file is retried once. If it then passes, it is marked flaky and is not reused until it passes cleanly 3 times.
- **Expiry.** Baselines expire after 7 days, files that use time or randomness after 24 hours, and a file is reused at most 20 times.

## Savings, honestly

Savings are reported two ways only: the **measured wall-clock** of the CI ONCE step, and an **estimate** of billed minutes using GitHub's per-job rounding. On test-heavy repositories we expect roughly 25–45% less test time (an estimate, not yet measured on GitHub). Your number depends on how much your tests share code, and shadow mode shows it to you before anything changes.

## Inputs

All optional.

| Input                 | Default               | Meaning                                                                                                                                                                              |
| --------------------- | --------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `mode`                | `shadow`              | `shadow`: full run plus a report of what would be reused. `enforce`: run what is needed, reuse the rest. `full`: run everything. `audit`: full run that checks every reuse decision. |
| `test-command`        | detected              | Your test command. Used for full runs and as the fail-safe.                                                                                                                          |
| `jest-bin`            | detected              | How to call Jest for selective runs (`npx jest`, `yarn jest`, `pnpm jest`).                                                                                                          |
| `working-directory`   | `.`                   | Where the project lives.                                                                                                                                                             |
| `extra-global-inputs` | empty                 | Extra glob patterns whose change forces a full run.                                                                                                                                  |
| `matrix`              | empty                 | In matrix jobs, pass `${{ toJSON(matrix) }}` so each leg keeps its own baseline.                                                                                                     |
| `comment`             | `false`               | Also post the receipt as one pull request comment, updated on each run.                                                                                                              |
| `github-token`        | `${{ github.token }}` | Used for the comment and for pruning old baselines.                                                                                                                                  |

## Outputs

| Output                                 | Meaning                                                                        |
| -------------------------------------- | ------------------------------------------------------------------------------ |
| `mode`                                 | The mode that ran.                                                             |
| `test-files-run` / `test-files-reused` | Test files run and reused.                                                     |
| `tests-run` / `tests-reused`           | Individual tests run and reused (reuse happens per file).                      |
| `estimated-minutes-saved`              | Estimated billed minutes saved (each job rounded up to a whole minute).        |
| `fell-back`                            | `true` if CI ONCE ran your full test command instead of selecting.             |
| `reason`                               | The top reason for what ran, or why it fell back.                              |
| `escapes`                              | Shadow and audit: failing tests that selection would have reused. Should be 0. |

## Escape hatches

- Add the label **`ci-once:full`** to a pull request.
- Put **`[ci full]`** in a commit message.
- Set **`mode: full`**.

## Limitations

v1 supports **Jest, a single package, on GitHub-hosted Linux runners**. Anything else runs your normal full test suite and says why: workspaces and monorepos, Jest `projects`, custom reporters, coverage thresholds on runs that collect coverage, test commands that do more than run Jest, and Vitest.

The Actions cache is branch-scoped: a pull request reuses results recorded on its base branch, not results from other pull requests.

Full list, including the trade-offs we chose for safety: [`docs/LIMITATIONS.md`](docs/LIMITATIONS.md).

## Troubleshooting

| What you see                                      | What to do                                                                                                                                                                                      |
| ------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `ci-once: command not found`                      | Open a new terminal window. If it is still missing, run the install line again.                                                                                                                 |
| The install line fails with a 503 error           | GitHub's file server is busy. Run the line again.                                                                                                                                               |
| `init` says `no-jest`                             | It found no Jest in the `package.json` at the top of the repository. Vitest and other test runners are not supported yet.                                                                       |
| `init` says `no-test-step`                        | Your workflow has no plain test step such as `run: npm test`, or it sits in a multi-line `run:` block. Replace that step by hand with the [example](#full-example-workflow), or use `--create`. |
| `init` says `already`                             | CI ONCE is already in this project's workflow.                                                                                                                                                  |
| `pull requests need the GitHub CLI`               | Install [`gh`](https://cli.github.com) and run `gh auth login`.                                                                                                                                 |
| The receipt says it ran the full suite every time | The receipt gives the reason. Check that your workflow also runs on pushes to the default branch, because only those record a baseline. Then see [Limitations](#limitations).                   |

## FAQ

**Can it turn a red build green?**
That is the one thing it must never do. A file is reused only if it passed last time and every recorded input is byte-for-byte the same. Anything it cannot see makes the file never reusable.

**What if CI ONCE itself breaks?**
It runs your full test command and reports `fell-back=true` with the reason.

**Do I need an account or an API key?**
No. Everything stays in your repository's Actions cache and artifacts.

**Is my data safe?**
Environment values are stored as salted hashes, except `TZ`, `CI`, `NODE_ENV` and `LANG`. Secret-like keys are never stored, and a test that reads one is never reused. See [`docs/SECURITY.md`](docs/SECURITY.md).

**What about coverage?**
In `enforce` mode coverage covers only the files that ran, and the receipt says so. Upload coverage from full runs (pushes to the default branch).

## How it compares

Others solve parts of this problem well:

- **Bazel** and **Nx** cache and skip work across a build graph, and are strongest when you adopt their build model.
- **Datadog** Test Impact Analysis and **Trunk** offer test selection and flaky-test tooling as hosted services.
- **land-action** and similar actions skip work in GitHub Actions.

CI ONCE's angle: a one-line install, no account, per-test-file reuse with a proof receipt, proven in shadow mode on your own repository before it changes anything.

## Roadmap (not built yet)

- A hosted store for reuse across branches and pull requests.
- Vitest, then Playwright and pytest.
- A whole-workflow waste audit, in dollars.
- Running the test selection on your own machine.

## Contributing

```bash
npm ci && (cd fixtures && npm ci) && (cd demo/orange && npm ci)
npm run check          # typecheck, lint, unit tests
npm run test:fixtures  # real Jest runs on small fixture projects
npm run build:dist     # rebuild dist/ (committed; CI checks it is current)
```

| Folder                              | What is in it                                          |
| ----------------------------------- | ------------------------------------------------------ |
| `cli/`, `install.sh`, `install.ps1` | The `ci-once` command and its installers               |
| `action.yml`, `src/`                | The GitHub Action                                      |
| `packages/core/`                    | Decides which test files to run                        |
| `packages/jest-recorder/`           | Records what each test file uses                       |
| `packages/runner/`                  | Runs Jest and writes the receipt                       |
| `dist/`                             | The built Action that GitHub runs                      |
| `demo/orange/`, `fixtures/`, `e2e/` | The demo app, small test projects and the safety audit |

Design decisions are in [`docs/DECISIONS.md`](docs/DECISIONS.md).

## License

[MIT](LICENSE)
