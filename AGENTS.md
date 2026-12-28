# Tempo contributor guide
Read the relevant numbered spec first. Update its criteria before changing user-visible semantics. Keep chess rules pure Swift, search offline, data local, UI on MainActor and durable writes isolated. Treat attempts as immutable events. Never ship unverified content or invented metrics. English and Russian are peers. Preserve original art and provenance.

Edit project.yml then run xcodegen generate and include the shared project. Run swift test --package-path Packages, the puzzle verifier and both simulator builds (see docs/TESTING.md). Run slow perft in release. Check the smallest watch and Dynamic Type for board changes. Do not edit signing identities or publish without authorization.
