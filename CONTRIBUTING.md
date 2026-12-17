# Contributing to MossNostrKit

Thank you for contributing to MossNostrKit. Repository metadata, public
documentation, and code comments must be written in English so that the public
history remains consistent and accessible.

## Code of Conduct

Everyone taking part in this project is expected to follow the
[Code of Conduct](CODE_OF_CONDUCT.md).

## Trademarks

Contributions are welcome, but the Mosavi name, logo, and icons are not
licensed for reuse. See [TRADEMARKS.md](TRADEMARKS.md) before publishing a
fork.

## Commit Messages

Use the Conventional Commits format:

```text
<type>(<optional-scope>): <imperative summary>
```

Allowed types:

- `feat`: a new user-visible capability
- `fix`: a bug fix
- `refactor`: a code change without a behavior change
- `test`: test additions or corrections
- `docs`: documentation-only changes
- `build`: package or build-system changes
- `ci`: continuous-integration changes
- `chore`: repository maintenance
- `perf`: a performance improvement

Examples:

```text
feat(relay): add external transport diagnostics
fix(encryption): reject invalid NIP-44 padding
refactor(package)!: remove the compatibility product
ci: pin Xcode 26.5 and Swift 6.3.2
```

Requirements:

- Write the subject and body in English.
- Keep the subject at 72 characters or fewer.
- Use an imperative summary and do not end it with a period.
- Use `!` before `:` for a breaking change and explain the impact in the body.
- Keep each commit focused on one logical change.

## Pull Requests

Pull request titles follow the same Conventional Commits format because the
title becomes the commit subject when the pull request is squash-merged.

Every pull request must:

- use an English title and description;
- complete all sections in the pull request template;
- explain what changed and why;
- list the validation that was performed;
- identify breaking changes explicitly, or state `None.`;
- update documentation and tests when public behavior changes;
- disclose new dependencies or third-party source material.

Draft pull requests may contain incomplete implementation details, but their
title and description must still follow the repository format.

## Validation

Before requesting review, run the checks relevant to the change:

```bash
swift build
swift test --filter MossNostrKitTests
swift test --filter MossNostrKitRelayTests
```

If a check was not run, explain why in the pull request's `Testing` section.

## Merge Policy

- Changes to the default branch must be made through a pull request.
- Required checks and review discussions must be resolved before merging.
- Pull requests are squash-merged to keep a linear public history.
- Force pushes and direct commits to the default branch are not allowed.

## Releases

- Use semantic version tags without a `v` prefix, for example `0.2.0`.
- Create annotated tags only from a commit on the default branch after
  validation passes.
- Write tag annotations and release notes in English.
- Published tags must not be moved or deleted.
