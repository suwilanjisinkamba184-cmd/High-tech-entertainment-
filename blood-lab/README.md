# Blood language — isolated evaluation

This directory is an experimental evaluation area for the Blood programming language.
It does not replace or modify HTE Universe's production Flutter, Kotlin, JavaScript,
TypeScript, website, or backend code.

## What the GitHub check does

The `Blood smoke test` workflow installs the official Blood toolchain on a clean
Ubuntu runner, creates the starter project using `blood new`, and runs the
starter project's tests and program.

## Run locally (Linux/macOS)

```sh
curl -fsSL https://blood-lang.org/install.sh | sh
export PATH="$HOME/.blood/bin:$PATH"
blood --version
blood new hello
cd hello
blood test
blood run
```

## Important

Blood is pre-alpha and its APIs and compiler behavior may change before 1.0.
The workflow is an isolated toolchain smoke test, not approval to use Blood in
production or to migrate any HTE application. Review compiler output and
benchmark representative workloads before considering wider adoption.

Official project: https://github.com/anomalyco/blood
