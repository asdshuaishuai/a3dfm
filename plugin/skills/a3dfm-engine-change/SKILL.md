---
name: a3dfm-engine-change
description: Change the a3dfm engine itself (packages/, the criteria register) the way the project's norms ask - spec first, a direction gate, three layers of recursion (R1 criteria, R2 mechanism, R3 spec) and a receipt-backed gate before every commit. Use when about to edit the engine's own code in a checkout of the repository, when the plugin's hooks deny a change under packages/ or a git commit, or when a round keeps failing on the same criterion.
license: AGPL-3.0-only
compatibility: Requires a checkout of the a3dfm repository (packages/, tests/, npm), Node.js 22+ and the plugin's command line. The hooks run only in a client that implements Agent Plugins hooks (or reads hooks/hooks.json) and sends a tool profile.
metadata:
  author: kelthas
  plugin: a3dfm
---

# Changing the engine: spec first, three layers of recursion

The engine is only an engine; the flow that keeps a change honest lives here, in the plugin. A
change to `packages/` or to the criteria register is a **spec card** with **rounds**, and every
round ends with a gate that carries a receipt before its commit. The command line is
`../../bin/a3dfm.mjs` from this skill (`npm run agent -- …` in a checkout); `a3dfm spec …`
manages the card, `a3dfm criteria …` judges it, and the plugin's hooks deny what skips a step.

## When this applies

- You are about to edit a file under `packages/` (the engine's core, wasm boundary or runtime),
  or `plugin/lib/criteria/` (the register of the four baselines' criteria).
- A hook denied such an edit, or denied a `git commit`: its reason names the step that is
  missing; this skill says how to take it.
- A criterion keeps failing and you are about to patch the same spot again.

Scene work (a scene file, `applyScene`, framing, materials) is the other skill,
`a3dfm-scene-authoring`; `rsi` there is a controlled search over scene parameters, not this.

## The card

A change starts with a card: `specs/<slug>/card.md` in the project, one per piece of work,
kept with the work and committed with it. `a3dfm spec open <slug>` writes it from the template
(`references/card-template.md`) and refuses it until it says enough to work by:

- **目标** — one sentence that can be accepted or refused.
- **方向** — the lines it follows (the authority's principles, the design doc's entries) and,
  in as many words, what it will **not** do.
- **层级** — engine mechanism, page layer, or tooling.
- **不变量** — which hashes, digests and rules must not move, and which scenes must stay
  byte-identical.
- **判据表** — the criteria by id from the register (`a3dfm criteria list`), each with its
  measurement, tolerance, baseline and target.
- **穿模** — for every pair of surfaces this change brings near or through each other: which
  criterion scans it and over which ticks. "Not involved" needs its reason.
- **基线记录** — the values measured before the work, with where and when.
- **预算** — the round ceiling (12 unless said), time, risk.

Until the card says all of this, `a3dfm spec round start` refuses it as `spec open` does.
A card may be revised: `a3dfm spec revise --reason "…"` raises its version and keeps the
reason. A criterion is retired, relaxed or rebaselined only by a revision that names it and
carries the user's confirmation (`--criteria <ids> --confirmed-by-user`), and that is the only
thing that lets the register change. **A change of direction is the user's to confirm.**

## The direction gate

Before each round, answer the three questions in a line and give it to the round
(`--direction "…"`): is this a general concept or an adaptation to one scene; does it pass the
principles and what is frozen; is the default byte-identical. A round without the answers is a
round that has not started.

## A round

```sh
a3dfm spec round start [--layer R1] --direction "<the three answers>"
#   one causal change, and only one
a3dfm criteria receipt --out tmp/receipt.json      # or: the gate npm test, and the receipt after
a3dfm spec round end --gate pass --receipt tmp/receipt.json --changed "what changed" --before .. --after ..
git commit                                          # the hooks allow it now, and only now
```

A round is **one causal change**, judged by the card's criteria in the order *invariants first*:
the worst failing criterion is the one to go for, and its id is `--worst` when the round fails
(`--gate fail --worst <id>`). A pass needs a receipt (`a3dfm criteria receipt`) with no failure
in it; criteria that need a browser are counted and named, not judged. The exit of every round
is the same: a green tree, committed, and every clipping pair in the card scanned.

## The three layers

- **R1, the criterion round.** Run the card's criteria, take the worst failure, change one
  cause, gate, write the round. When the **same criterion fails three R1 rounds in a row**, the
  fourth is refused: go to R2.
- **R2, the mechanism round.** Stop patching where the symptom is. Diagnose in one of three
  ways: the criterion itself is wrong (R3); the engine lacks a mechanism — build the general
  one (the ABI list in `docs/engine/hard-rules-and-abi.md`, MoonBit tests and analytic oracles, off by default and
  byte-identical); the change sits on the wrong layer — revert the patch and put it where it
  belongs. Then back to R1. After **two R2 rounds** without converging, R3.
- **R3, the spec round.** `a3dfm spec round start --layer R3`, then `a3dfm spec revise` with the
  evidence: the criterion's statement, tolerance or scope, or the direction — the last only with
  the user's confirmation. The revision ends the round, and it is back to R1.

The card's budget (12 rounds) is the ceiling: `a3dfm spec round start` refuses past it.

## When the change moves the ABI

A change that adds or moves an entity field, a command, an environment parameter or a header
bumps `PROTOCOL_VERSION` and `PLAN_VERSION` together (the ABI list in `docs/engine/hard-rules-and-abi.md`). From that
moment every tool of this plugin refuses the build in the checkout — `the engine's ABI moved…` —
because the plugin's reference and tools are written against the pair in `plugin/engine.json`
(`abi`). That refusal is the point, not an obstacle: do not work around it. Bring the plugin up,
in this order: write the Protocol and Plan the engine speaks now into `abi` (the record of the
engine version the plugin follows is a released fact, and stays as it is until the next engine
version is cut), run `npm run llms`, read in the reference what the change moved, and update
what the skills and the tools say of it; then the tools run again. A released engine version
outside the plugin's window is another matter — that refusal names the version to upgrade to.

## Before anything moves, collides or comes near

1. **Declare, then judge.** What must not interpenetrate declares a collider (`engine.collider`);
  the engine infers none from shapes.
2. **A collider is never smaller than the surface it stands for** — or the mesh passes through
   unseen; a skinned creature's colliders are judged at the evaluated pose (CC-16, CC-21).
3. **No dark corners**: props against bodies, hair against shoulders, limb against limb of one
   skeleton are scanned by the mesh-to-mesh and limb-to-limb rulers (CC-20, CC-22).
4. **Scan the whole run, not samples**: two keys can pass through each other between samples
   (CC-23); a changed track is scanned again.
5. **Contact is a constraint, not a hand-tuned key**: feet and hands land where contact
   constraints and `bakeIK` put them, joint limits are enforced (MO-06).
6. **Parts sharing a datum are offset**: both backends test depth with `LEQUAL`, so coincident
   faces are decided by draw order — separate them, or close the thin section.
7. **Fast things get a ceiling**: particles before a thin wall have a speed limit, or wait for
   continuous collision (PH-08); until then nothing stands behind a thin collider.
8. **Not checked is not done**: a change that brings surfaces together fills the card's 穿模
   line, and its criteria are scanned before anything is committed.

## What the hooks enforce, and what they do not

`hooks.json` runs `a3dfm hook` before and after every tool call a client can intercept, in a
client that implements the hooks of Agent Plugins (ZCode and Claude Code read `hooks/hooks.json`
instead) and sends a tool profile:

- a change under `packages/` with **no card open** is denied;
- a change to the register with **no revision that released a criterion** is denied;
- `git commit` while the open card's round is not a receipt-backed pass — or while a governed
  file changed after that pass — is denied.

They cannot: see a change made through a shell command, a commit made by another tool than a
shell's `git commit`, or anything in a client that runs no hooks or sends no profile. There the
force of this flow is this skill and the commands, and nothing pretends otherwise. A person
switches the hooks off with `a3dfm hooks off` (it writes `specs/.hooks-off`); with a card open,
that is not yours to do.

## Stopping

All criteria pass: `a3dfm spec close --summary "…"`, and an entry with its evidence in the
authority's audit log (§20.1 of the design doc). The budget is spent: write what was reached,
the evidence and the advice for the next card, then close. Something only the user can decide:
stop and ask, and write it under the card's 待定事项.

## Commands

```sh
a3dfm spec open <slug>
a3dfm spec status [--slug <slug>]
a3dfm spec round start [--layer R1|R2|R3] [--direction "<three answers>"]
a3dfm spec round end --gate pass --receipt receipt.json [--changed ..] [--before ..] [--after ..]
a3dfm spec round end --gate fail --worst <criterion> [--summary ".."]
a3dfm spec revise --reason "…" [--criteria <ids> --confirmed-by-user]
a3dfm spec close [--summary "…"]
a3dfm criteria list [TM|PH|MO|CC]      a3dfm criteria run <id|prefix|all>      a3dfm criteria receipt --out receipt.json
a3dfm hooks status
```
