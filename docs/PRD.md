# Token Visualizer PRD

## 1. Product Thesis

Token Visualizer is a local-first macOS intelligence surface for understanding AI usage as a living spatial object instead of a billing table.

The product turns token consumption, model selection, provider mix, task type, time, and cost into a compact menu bar instrument and an expansive studio view. The menu bar should answer "what is happening right now?" in one glance. The studio should answer "how is my AI work changing over time?" with enough depth to support habit changes, budgeting, workflow tuning, and creative reflection.

The original inspiration is not "a chart app in the menu bar." It is a personal observatory for AI work: every provider, model, task type, and spike becomes part of a geometric artifact that makes invisible compute feel tangible.

## 2. Why This Needs To Exist

AI usage is becoming daily infrastructure, but the user experience around usage is still fragmented:

- Provider dashboards are isolated from each other.
- Token counts are abstract and hard to emotionally parse.
- Cost and context-window pressure are usually discovered after the fact.
- Cursor, Claude Code, ChatGPT, API use, and other tools do not share one local narrative.
- Power users cannot easily see which workflows are consuming attention, money, or context.
- Existing usage screens feel like accounting software, not a creative instrument.

Token Visualizer should make AI usage legible without making it boring. It should feel like a system monitor, a sculpture, and a work diary converging in one native macOS app.

## 3. Target Users

### Primary User: AI-Native Builder

The primary user works across Claude Code, Cursor, OpenAI, Anthropic, Gemini, local logs, and API experiments. They want to know which tools are doing the most work, which tasks are expensive, when usage spikes, and whether their workflow is becoming more efficient.

Needs:

- Fast menu bar access with zero ceremony.
- Local data ingestion from files and tool logs.
- Clear provider and model breakdowns.
- Cost and token pressure awareness.
- A beautiful visual object that makes usage patterns memorable.

### Secondary User: Solo Founder Or Indie Hacker

This user pays for multiple AI subscriptions and APIs. They need to understand weekly and monthly burn without living in billing portals.

Needs:

- Provider-level budget awareness.
- Monthly summaries.
- Exportable snapshots.
- An opinionated but trustworthy model of "where the usage went."

### Secondary User: AI Researcher / Power User

This user experiments with prompts, models, and agents. They care about pattern discovery and traceability.

Needs:

- Import flexibility.
- Granular metadata.
- Model comparison.
- Timeline views.
- Reproducible local data.

## 4. Product Principles

### Native Before Novel

The app must feel correct on macOS before it tries to feel magical. The menu bar item must always appear, remain stable, and behave like a real system-surface app. Novel visuals are not a substitute for working AppKit fundamentals.

### Local-First By Default

Usage data can reveal sensitive work habits and project details. The default product must work locally with local files and local persisted state. Any cloud sync or account system should be optional and explicit.

### Concrete Over Abstract

Tokens are abstract. The app should translate them into forms, heights, layers, mass, brightness, motion, and timeline changes so the user can feel scale immediately.

### Beauty With Accountability

The visualization can be expressive, but it must remain explainable. Every visual encoding needs a legend, hover/click detail, or textual summary that maps the art back to real usage.

### Menu Bar As Instrument

The menu bar is not a tiny marketing surface. It is the app's cockpit. It should show status, expose immediate actions, and open the studio reliably.

## 5. Core Product Surfaces

### 5.1 Menu Bar Item

The menu bar item is the app's always-available entry point.

Requirements:

- It must be implemented through a deterministic native menu bar architecture.
- It must visibly appear when the app launches.
- It must survive app rebuilds, Xcode run, direct app launch, and relaunch.
- It must not depend on fragile SwiftUI scene behavior unless proven stable.
- It must expose a recognizable icon or short label.
- It must have a tooltip: "Token Visualizer."
- It must open the menu surface on click.
- It must include a route to the full Studio window.
- It must provide an obvious quit action during development builds.

Recommended architecture:

- Use an AppKit `NSApplication` lifecycle.
- Retain the app delegate strongly for the lifetime of the process.
- Create and retain an `NSStatusItem` from `NSStatusBar.system`.
- Use an `NSPopover` or custom anchored `NSPanel` only after the status item exists.
- Log status-item installation with a dedicated subsystem/category.
- Add a smoke test or launch diagnostic path that confirms the status item creation path runs.

Non-negotiable acceptance criteria:

- A clean launch displays the Token Visualizer menu bar item.
- A screenshot of the full menu bar shows the Token Visualizer item.
- Logs confirm the status item installation path ran.
- Clicking the item opens the Token Visualizer surface.
- Closing all windows does not terminate the app unless the user quits.

### 5.2 Menu Bar Popover / Compact Dashboard

The compact dashboard should answer what happened today without forcing the user into a full window.

Content:

- Today token total.
- Today estimated cost.
- Dominant provider.
- Dominant task type.
- Comparison to previous day or rolling baseline.
- Mini 3D usage sculpture or compact symbolic glyph.
- Quick toggles for Today, Week, Month.
- Import data action.
- Open Studio action.
- Preferences action.
- Quit action.

Interaction:

- Opens immediately on status item click.
- Anchored visually under the menu bar item.
- Dismisses when the user clicks outside.
- Does not steal focus in a way that feels surprising.
- Keyboard navigable for core actions.

### 5.3 Studio Window

The Studio is the primary analytical and visual workspace.

Content zones:

- Header with current range, total tokens, cost, and change.
- Provider breakdown.
- Model breakdown.
- Task mix.
- Timeline chart.
- 3D sculpture viewport.
- Import/source panel.
- Insight cards.

Core questions answered:

- Which provider did I use most?
- Which model did I use most?
- Which task type consumed the most tokens?
- When did usage spike?
- Did cost increase because of volume, provider mix, or output-heavy work?
- Is my AI workflow becoming more efficient or more expensive?

### 5.4 Import And Source Management

The first product version should support local file import before live integrations.

Supported imports:

- JSON usage files.
- CSV usage files.
- Sample fixture files.
- Future: Claude Code logs.
- Future: Cursor usage exports.
- Future: OpenAI usage API export.
- Future: Anthropic usage/admin export.

Import requirements:

- Import should validate records before mutation.
- Invalid rows should produce clear row-level errors.
- Duplicate detection should prevent accidental double counting.
- The user should be able to clear imported data.
- The user should see source provenance for every aggregate.

### 5.5 Preferences

Preferences should be small but real.

Settings:

- Default time range.
- Currency display.
- Provider color customization.
- Menu bar display mode: icon, label, icon plus total.
- Privacy mode: hide cost, hide provider names, or blur details.
- Data retention controls.
- Reset local data.
- Diagnostics export for debugging.

## 6. Visual System

### 6.1 Sculpture Mapping

The visual object should preserve the core inspiration:

- Provider identity maps to color and footprint.
- Magnitude maps to height, mass, or volume.
- Task mix maps to horizontal strata or material bands.
- Time maps to position, rings, or timeline buckets.
- Cost maps to glow intensity, edge heat, or secondary annotation.
- Cached tokens map to translucent internal layers.
- Output-heavy work can stretch upward or outward differently from input-heavy work.

### 6.2 Provider Forms

Suggested provider geometry:

- OpenAI: clean monolithic pillar with precise bevels.
- Anthropic: warm faceted prism with calmer massing.
- Cursor: stacked technical blocks or code-like slabs.
- Google: luminous shard or multi-plane prism.
- Local/Other: neutral ceramic column or wireframe proxy.

### 6.3 Task Materials

Suggested task encodings:

- Coding: machined metal / grid etching.
- Writing: matte paper / soft layered surface.
- Research: glass / translucent depth.
- Planning: stone / structured bands.
- Debugging: warning-line grooves or darker seams.
- Chat/general: smooth neutral material.

### 6.4 Style Direction

The product should avoid generic chart-dashboard styling. The direction should feel:

- Monochrome-first with meaningful provider accents.
- Premium, instrument-like, and calm.
- Spatial without becoming gimmicky.
- Data-rich without visual noise.
- Native macOS, not a web dashboard pasted into a window.

## 7. Data Model

### 7.1 Usage Event

Minimum fields:

- `id`
- `timestamp`
- `provider`
- `model`
- `inputTokens`
- `outputTokens`
- `cachedTokens`
- `totalTokens`
- `estimatedCost`
- `task`
- `source`
- `sourceRecordID`
- `importedAt`

Optional fields:

- `project`
- `conversationID`
- `tool`
- `requestType`
- `latency`
- `contextWindow`
- `error`
- `metadata`

### 7.2 Aggregates

The app should compute:

- Total tokens by range.
- Cost by range.
- Provider totals.
- Model totals.
- Task totals.
- Input/output/cached splits.
- Timeline buckets.
- Previous-period comparisons.
- Largest spike.
- Most expensive model.
- Most efficient provider by cost per useful output where available.

### 7.3 Time Ranges

Supported ranges:

- Today.
- Yesterday.
- Last 7 days.
- Week to date.
- Month to date.
- Last 30 days.
- Custom range.

## 8. Insight System

The app should eventually generate plain-language insights from local aggregates.

Examples:

- "Cursor accounted for 58% of coding tokens this week."
- "Your output tokens spiked 2.4x yesterday, mostly from Anthropic."
- "Research tasks are low frequency but high cost."
- "Cached tokens increased this week, which may indicate more repeated context reuse."
- "Your total usage is up, but cost per 1K tokens is down because the provider mix shifted."

Insight requirements:

- Insights must be traceable to visible data.
- The app should avoid moralizing usage.
- The user should be able to dismiss or hide insight cards.
- Future AI-generated insights must run locally or require explicit opt-in.

## 9. Privacy And Trust

Token Visualizer should assume usage data is sensitive.

Requirements:

- No network calls in the MVP unless explicitly triggered.
- Local persistence only.
- Clear import provenance.
- User-owned data deletion.
- No silent telemetry.
- No hidden background upload.
- Diagnostic export must redact sensitive paths by default.

Trust-critical UX:

- Show exactly where data came from.
- Show when data was last imported.
- Show whether values are estimated or exact.
- Make reset/destructive actions visible and confirmed.

## 10. Technical Requirements For The Rebuild

### 10.1 Platform

Target:

- macOS native app.
- Swift.
- AppKit for lifecycle/menu bar foundation.
- SwiftUI can be used for panels/windows after AppKit lifecycle is stable.
- SceneKit, RealityKit, Metal, or another native rendering layer can be evaluated for the visualization.

### 10.2 Architecture

Recommended modules:

- `AppShell`: AppKit lifecycle, status item, windows, diagnostics.
- `DataCore`: import parsing, validation, aggregation.
- `VisualizationCore`: geometry mapping and scene construction.
- `DesignSystem`: colors, materials, typography, spacing.
- `Studio`: full analytical window.
- `MenuSurface`: compact menu bar dashboard.
- `Persistence`: local storage.
- `Diagnostics`: logging and health checks.

### 10.3 Launch Diagnostics

The rebuild must include deterministic diagnostics for the exact class of failure that broke the prototype.

Required diagnostics:

- App delegate initialization log.
- Application did-finish-launching log.
- Status item creation log.
- Status item button/title/image log.
- Popover/panel creation log.
- Studio window creation log.
- A development-only visible fallback label if icon assets fail.

### 10.4 Testing

Required test coverage:

- JSON import parsing.
- CSV import parsing.
- Invalid record handling.
- Duplicate import handling.
- Timeline bucketing.
- Provider aggregation.
- Task aggregation.
- Cost aggregation.
- Empty state aggregation.
- Launch diagnostics unit coverage where possible.

Required manual verification:

- Build from clean checkout.
- Run tests.
- Launch from Xcode.
- Launch built app directly.
- Confirm menu bar item visibility with full menu bar screenshot.
- Click menu bar item and confirm surface opens.
- Open Studio from menu surface.
- Quit from menu surface.

## 11. MVP Scope

### MVP Must Include

- Native macOS menu bar item.
- Compact dashboard.
- Studio window.
- JSON import.
- CSV import.
- Local persistence.
- Provider/model/task/time aggregation.
- 3D or spatial visualization.
- Timeline chart.
- Clear empty state.
- Clear import error state.
- Local-only privacy posture.

### MVP Should Not Include

- Accounts.
- Cloud sync.
- Billing-provider OAuth.
- Background scraping of private tool data.
- AI-generated recommendations.
- Complex collaboration features.
- Overly elaborate animation before the data and menu bar foundation are stable.

## 12. Milestones

### Milestone 0: Foundation Reset

Goal: Replace the broken prototype with a spec-first branch.

Deliverables:

- PRD committed to the repo.
- Old implementation removed.
- Fresh technical plan can be written without fighting broken app state.

### Milestone 1: Native Shell

Goal: Prove the app can reliably exist as a macOS menu bar app.

Deliverables:

- AppKit lifecycle.
- Visible status item.
- Compact placeholder panel.
- Studio placeholder window.
- Quit action.
- Launch diagnostics.
- Manual screenshot proof.

### Milestone 2: Data Core

Goal: Restore useful local data handling without UI complexity.

Deliverables:

- Usage event model.
- JSON parser.
- CSV parser.
- Validation.
- Aggregation.
- Persistence.
- Tests.

### Milestone 3: Analytical UI

Goal: Build the product's useful dashboard.

Deliverables:

- Menu dashboard.
- Studio layout.
- Provider/model/task breakdowns.
- Timeline.
- Empty/import/error states.

### Milestone 4: Sculpture

Goal: Reintroduce the inspired visual object.

Deliverables:

- Stable visualization engine.
- Provider forms.
- Task strata.
- Timeline/range-driven scene updates.
- Legend and explanation.

### Milestone 5: Integrations

Goal: Move beyond manual files once the local product is trustworthy.

Candidate integrations:

- Claude Code local usage.
- Cursor export/log support.
- OpenAI usage export.
- Anthropic usage export.
- Gemini usage export.

## 13. Open Questions

- Should the primary menu bar item show a symbolic icon, the current token total, or both?
- Should Studio prioritize the sculpture or the analytical chart on first open?
- What is the canonical task taxonomy?
- How should the app infer task type when source data lacks it?
- Should cost be required, estimated, or optional per provider?
- Should the app support manual editing of imported records?
- How much animation is useful before it distracts from trust?

## 14. Explicit Lessons From The Broken Prototype

The previous implementation proved the product idea but failed the most important native requirement: the menu bar item was not reliably visible.

Do not rebuild by blindly restoring the previous code. The next implementation must start with a verified native app shell and only then add SwiftUI surfaces, import logic, charts, and 3D rendering.

The first working rebuild milestone is not "the visualization looks cool." It is:

- The process launches.
- The app delegate runs.
- The status item is created.
- The menu bar item is visible.
- The menu surface opens.
- The app can quit cleanly.

Only after that is true should the product earn back complexity.

