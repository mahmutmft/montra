# Montra project context

Montra is a native, local-first iPhone finance app for personal use, with possible App Store distribution later. See the [Phase 0 plan](phase-0/README.md) for product requirements, architecture, and implementation gates.

The current Mac has Swift 6.2.3 and Command Line Tools. The first implementation target is a permanent SwiftPM library with Swift Testing. Future adapters are SwiftUI, provisionally SwiftData, App Intents, and WidgetKit. The package is independent of those frameworks. The approved Milestone 2 scope is the package only. Native application work is deferred.

Package validation commands are `swift build` and `swift test`. Keep real financial records out of GitHub, test fixtures, and CI. Use issue-linked branches, focused PRs, independent review, and explicit owner approval before merge. The upstream default branch is `master`.
