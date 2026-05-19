# Token Visualizer

Token Visualizer is a local-from-scratch macOS menu bar app built in `SwiftUI + SceneKit` to turn token usage into a geometric 3D art object.

The current prototype is designed around four visual jobs:

- provider identity = persistent accent color
- magnitude = tower height
- time = chart buckets in Studio
- task mix = tower strata with different material character

## What It Does

- lives in the macOS menu bar using `MenuBarExtra`
- shows `Today`, `Week`, and `Month` usage
- separates usage by provider: `OpenAI`, `Anthropic`, `Cursor`, `Google`
- visualizes provider usage as ordered geometric towers in 3D
- visualizes task mix as horizontal tower strata
- imports local `.json` and `.csv` token usage files
- includes a larger Studio window with a provider-aware time-series chart
- includes unit tests for JSON/CSV import aggregation and timeline bucketing

## Project Layout

- [project.yml](./project.yml)
  XcodeGen project definition
- [TokenVisualizer/App/TokenVisualizerApp.swift](./TokenVisualizer/App/TokenVisualizerApp.swift)
  app entry, menu bar scene, studio window
- [TokenVisualizer/App/AppModel.swift](./TokenVisualizer/App/AppModel.swift)
  observable app state and derived UI strings
- [TokenVisualizer/Data/TokenDataPipeline.swift](./TokenVisualizer/Data/TokenDataPipeline.swift)
  import models, aggregation, timeline construction, sample data
- [TokenVisualizer/Views/MenuBarRootView.swift](./TokenVisualizer/Views/MenuBarRootView.swift)
  compact menu bar popover
- [TokenVisualizer/Views/StudioView.swift](./TokenVisualizer/Views/StudioView.swift)
  three-pane studio window with chart + sculpture
- [TokenVisualizer/Visualization/TokenSceneBuilder.swift](./TokenVisualizer/Visualization/TokenSceneBuilder.swift)
  SceneKit sculpture construction
- [TokenVisualizer/UI/DesignTokens.swift](./TokenVisualizer/UI/DesignTokens.swift)
  provider colors and task material definitions
- [TokenVisualizerTests/TokenDataPipelineTests.swift](./TokenVisualizerTests/TokenDataPipelineTests.swift)
  import/timeline tests

## Build From Scratch

This repo uses `xcodegen` to generate the Xcode project.

```bash
cd "/Users/kaviantoniovasudeo/Downloads/Token Visuallizer"
xcodegen generate
xcodebuild -project TokenVisualizer.xcodeproj -scheme TokenVisualizer -configuration Debug -destination 'platform=macOS' build
```

## Run Tests

```bash
cd "/Users/kaviantoniovasudeo/Downloads/Token Visuallizer"
xcodebuild -project TokenVisualizer.xcodeproj -scheme TokenVisualizer -configuration Debug -destination 'platform=macOS' test
```

## Launch The Built App

```bash
open "$HOME/Library/Developer/Xcode/DerivedData/TokenVisualizer-bfgryhpjaebvfzgssldgsjpajxcg/Build/Products/Debug/TokenVisualizer.app"
```

## Import Formats

The app accepts local `.json` and `.csv` files.

### JSON

Expected shape:

```json
[
  {
    "timestamp": "2026-05-19T09:00:00Z",
    "provider": "OpenAI",
    "model": "GPT-5.4",
    "input_tokens": 1000,
    "output_tokens": 2000,
    "cached_tokens": 500,
    "cost": 0.75,
    "task": "coding"
  }
]
```

### CSV

Expected headers:

```csv
timestamp,provider,model,input_tokens,output_tokens,cached_tokens,cost,task
```

The parser also tolerates closely related key variants like `inputtokens` and `totaltokens`.

## Included Fixtures

- [Fixtures/sample-token-usage.json](./Fixtures/sample-token-usage.json)
- [Fixtures/sample-token-usage.csv](./Fixtures/sample-token-usage.csv)

These can be used to verify import behavior quickly.

## Current Verification Status

The current prototype has been verified locally with:

- `xcodegen generate`
- `xcodebuild ... build` (exit 0)
- `xcodebuild ... test` (2 tests, exit 0)
- direct launch of the built `.app` (process stays running)

Known environment note:

- Xcode prints a `CoreSimulator is out of date` warning on this machine, but it has not blocked macOS build, test, or launch.

## Visual Design

The sculpture follows the core mapping:

- **Provider identity** — accent color and footprint shape (pillar, hex prism, chamfered block, shard)
- **Magnitude** — tower height scales with token volume
- **Task mix** — horizontal strata within each tower with material roughness/metalness
- **Time** — timeline chart in Studio (Today / Week / Month buckets)

Both the menu bar popover and Studio include an interactive 3D view with orbit drag, scroll zoom, zoom buttons, reset, and auto-rotate toggle.
