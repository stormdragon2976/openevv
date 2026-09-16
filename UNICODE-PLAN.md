# OpenEVV Unicode Character Support

This is the living implementation and acceptance record for
`unicode-character-support`. Update it whenever a checkpoint changes state,
whenever upstream is merged, and whenever a gate is added, removed, or run.

## Scope and public contract

OpenEVV will handle Unicode in the shared ECI text path so the CLI, Speech
Dispatcher, NVDA, and Windows application receive the same rendering.

- Ordinary `eciAddText` input is strict UTF-8. Invalid UTF-8 fails atomically
  and queues no part of the call. This intentionally ends support for raw
  Latin-1 and other unlabelled legacy byte input on that path.
- `eciUnicodeCodeSet` continues to select explicit UTF-16 input.
- Text is normalized to NFC, never NFKC.
- Extended grapheme clusters and emoji sequences are processed as units.
- Characters the selected language represents remain natural text. Japanese
  Unicode continues through the Japanese romanizer.
- A recognized symbol or complete emoji sequence uses its CLDR name in the
  selected locale, then the base locale, then English. Other named characters
  use their Unicode name. Anything unnamed becomes `U plus` followed by
  individually speakable uppercase hexadecimal digits.
- A BOM is ignored only at the beginning. Tabs and line endings remain
  separators. Joiners, variation selectors, modifiers, and tags are consumed
  by a recognized sequence; isolated ones use the name/hexadecimal fallback.
- A trailing grapheme or emoji prefix may be retained between consecutive
  `eciAddText` calls. It is flushed before an index, synthesis, language or
  setting change, clear, stop, or deletion so ordering remains deterministic.
- No new exported API entry point is planned.

This work adds intelligible Unicode rendering through the existing voices. It
does not add natural-speaking language models or voices.

## Repository workflow

The upstream remote is `origin` (`mudb0y/openevv`) and the development fork is
`fork` (`stormdragon2976/openevv`). Development is merge-only: never rebase or
force-push this branch.

At the beginning of a checkpoint and immediately before completing it:

1. Fetch `origin` and `fork`.
2. Fast-forward `fork/main` if `origin/main` is ahead and the fork has no
   unique commits.
3. Merge `origin/main` into this branch if the branch does not contain it.
4. Rerun that checkpoint's gates after any merge.
5. Commit focused changes, update this file, push the branch, and pause for
   explicit acceptance before beginning the next checkpoint.

Do not install packages, publish a release, or open an upstream pull request
without separate authorization.

## Pinned data and dependency policy

- Unicode Character Database: 17.0.0
- Unicode emoji data: 17.0
- CLDR: 48.2
- Runtime dependencies remain libc, libm, and pthreads.
- Required source data, licenses, and checksums will be vendored. A
  standard-library Python generator will produce compact deterministic C
  tables. Normal builds remain offline and gain no ICU dependency.
- Unicode or CLDR upgrades are separate reviewed work, not an automatic part
  of this branch.

## Checkpoints

| Checkpoint | State | Exit evidence |
| --- | --- | --- |
| 1. Repository and baseline | Accepted | Synchronized branch, this roadmap, current failure samples, and unchanged-engine baselines |
| 2. Pinned Unicode data pipeline | Not started | Licensed/checksummed sources, deterministic generator, offline regeneration/diff gate |
| 3. Unicode algorithms | Not started | Strict decoding, NFC, grapheme/emoji algorithms, conformance, allocation/overflow/sanitizer/fuzz tests |
| 4. Language mapping and semantic fallback | Not started | Natural supported text plus locale/name/hex fallback and required scenario tests |
| 5. Core ECI integration | Not started | Post-markup rendering, cross-call buffering/boundaries, UTF-16 and queue/index/settings coverage |
| 6. Official frontends | Not started | Speech Dispatcher, NVDA, CLI, Windows, SSML, CHAR/KEY/spelling/capitals coverage |
| 7. Cross-platform and accessibility acceptance | Not started | Full automated matrix and separate live Cthulhu, Fenrir, and NVDA listening acceptance |

## Checkpoint 1: repository and baseline

### Repository topology and synchronization

Recorded 2026-09-16 before checkpoint changes:

- `origin`: `https://github.com/mudb0y/openevv`
- `fork`: `git@github.com:stormdragon2976/openevv.git`
- `origin/main`: `0f2c8fad08c4fbfd1364b14993e3ccdcfcf9e6b6`
- old `fork/main`: `9b5b801fa618b727669d8cf40ddf02af8a21d826`
- divergence `fork/main...origin/main`: 0 ahead, 150 behind
- verified old `fork/main` was an ancestor of `origin/main`
- fast-forwarded `fork/main` to `0f2c8fa` without a force push
- created `unicode-character-support` at `0f2c8fa`

### Baseline build configuration

Recorded on Arch Linux x86_64, kernel 7.2.4-arch1-2, GCC 16.2.1,
GNU Make 4.4.1, and Python 3.14.7. The primary build used
`RULES=bytecode`; the default language build was US English, with the matrix
building all ten languages and the explicit UTF-16 probe building Japanese.

The aggregate SHA-256 over the checked-in top-level and per-language sample
hash files was:

```text
1124bece770cb46716c38e0dab0151aeb2841d8bc95a5ae91d43f29becc39e21
```

### Current Unicode failure samples

These were captured through a fresh Speech Dispatcher module process per
input, with server audio output, US English male voice 1, and default speech
settings. Each input produced PCM identical to the shown replacement text.

| Input | Existing replacement | Samples | PCM SHA-256 |
| --- | --- | ---: | --- |
| `😀` | `?` | 14,685 | `ef9d60a2f602ad2611e16503a6ef1ee419b6800e3ccc722f94ce24d384f3f8fd` |
| `Привет` | `??????` | 60,115 | `7aababddcb16a94353fd44a72c968e46766dba29c91f33ccfe2db1e83b891011` |
| `👩🏽‍💻` | `????` | 41,932 | `386a9a6c99e74797d3d21a9539ae30e359bc0dbcef27bd0503bc41c3c6fdbca0` |
| decomposed `café` | `cafe?` | 11,077 | `164de03cb790ee044a34b42313e165a206439b388fe815a9e905d85df2e8ec7a` |
| `x ≤ y → z` | `x ? y ? z` | 32,912 | `14c2dca8f1e19c07af152a715202c8a65f8b6a2caf13a0aa2d112c4476b126a6` |

These hashes document corruption, not desired future oracles.

### Unchanged-behavior baselines

The all-language matrix is the primary unchanged-engine gate. Its 979 cases
hash both PCM and interface reports and cover plain/ASCII text, existing UTF-8
cases, annotations with both input modes, index replies, all editable voices
and general parameters, dictionaries, repeat synthesis, and SSML. The focused
Speech Dispatcher test additionally covers protocol audio, settings, voices,
marks, spelling, KEY and CHAR, capitals, stop, pause, and recovery.

| Gate | Result |
| --- | --- |
| `make -j$(nproc) RULES=bytecode all so` | Pass; built the CLI/helper and `libeci.so.1` |
| `test/hash.sh` | Pass; canonical samples unchanged |
| `make RULES=bytecode say-test speechd-test sotest` | Pass; helper, protocol, settings, audio, marks, interruption, voices, spelling/CHAR/KEY, and shared-library callback smoke coverage |
| `make matrix` | Pass; 979/979 cases across ten languages unchanged |
| `git diff --check` | Pass before roadmap creation; rerun at checkpoint close |

The explicit UTF-16 isolation probe used Japanese because the current engine
only accepts wide code-set variants for its wide language families. For
SSML-shaped `<speak>日本語</speak>` input, UTF-8 and UTF-16 produced identical
858,649-sample PCM with SHA-256
`ee5bdea6889686aa12ba27396f76de3d188f92591dbb4d4bf5a2cdceb8e59f77`.

### Known baseline issues and boundaries

- Plain Japanese `日本語` passed as UTF-16 after selecting `0x80800` returned
  success but produced no PCM in the isolated probe. The equivalent UTF-8
  input produced 19,151 samples. Checkpoint 5 must characterize and retain or
  deliberately repair this behavior; the SSML-shaped equivalence above is the
  only explicit UTF-16 behavior currently claimed as verified.
- PCM and protocol completion do not prove intelligibility. No listening or
  screen-reader acceptance is claimed in checkpoint 1.
- No Windows, NVDA, 32-bit, sanitizer, or physical screen-reader run is part
  of this baseline checkpoint. Those remain checkpoint 7 gates.
- Existing build artifacts were present before this checkpoint. Tests rebuilt
  prerequisites selected by Make; they were not treated as pristine-release
  artifacts.

### Manual acceptance

Accepted by the user on 2026-09-16 after commit `abe7d9a` was pushed. The next
action is checkpoint 2 only when implementation work resumes; packaging and
local testing infrastructure do not begin that checkpoint.

## Upstream merge history

| Date | Upstream SHA | Action | Post-merge gates |
| --- | --- | --- | --- |
| 2026-09-16 | `0f2c8fad08c4fbfd1364b14993e3ccdcfcf9e6b6` | Fast-forwarded `fork/main` by 150 commits; created feature branch at the same tip, so no feature-branch merge commit was needed | Checkpoint 1 baseline listed above |

## Acceptance scenarios for later checkpoints

- Composed and decomposed supported text produce equivalent speech.
- Emoji sequences are announced once by semantic name, not as components or
  question marks.
- Unrecognized assigned and unassigned characters follow the documented
  Unicode-name/hexadecimal chain.
- Invalid UTF-8 fails without partial speech and does not poison the next
  valid call.
- Graphemes and emoji split between `eciAddText` calls behave like unsplit
  input.
- Index callbacks retain their order around expanded text.
- Speech Dispatcher does not duplicate symbols it has already named.
- Existing ASCII, audio, voice, annotation, rate, and interruption behavior
  remains unchanged except where the new UTF-8 contract explicitly requires
  change.
