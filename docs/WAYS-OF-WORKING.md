# Ways of Working: Evidence Before Closure

Work is closed only when the evidence matches the kind of change. A passing
unit test or a source-only review is not a substitute for the release evidence
required below.

## Documentation

Documentation-only work may be closed when the documentation change has been
reviewed, merged to `main`, and is therefore live in the repository. Release
archives are not evidence that repository documentation is live.

## Build and CI

Build and CI work may be closed only after a full point-release cycle has run
all affected build, test, package, and publish flows. The cycle must exercise
the supported platform matrix and confirm that the release jobs, caching,
timeouts, cancellation rules, and release assets behave as intended.

## Application dependencies and functionality

Dependency changes, runtime upgrades, and functionality refactors may be
closed only after the full release cycle has completed and the final release
artifact has been downloaded, extracted, and smoke-tested. The smoke test must
exercise more than superficial startup: it should traverse the affected
application paths and use the changed dependencies deeply enough to expose
missing DLLs, loader paths, packaging omissions, configuration errors, and
integration failures.

## Required closure record

The completion record should identify the merged `main` commit, release tag,
platform jobs, downloaded artifact, and the meaningful smoke tests performed.
If any required evidence is unavailable, the work remains open or is reported
as blocked with the missing evidence stated explicitly.
