# Token Visualizer

This branch intentionally resets Token Visualizer back to product definition.

The previous macOS prototype explored the right inspiration: a local-first menu bar instrument that turns AI token usage into a geometric, provider-aware visual object. The implementation itself became unreliable, especially around the native menu bar foundation, so the code has been removed from this branch instead of patched further.

Start here:

- [Product Requirements Document](docs/PRD.md)

The next rebuild should begin with a verified AppKit menu bar shell before reintroducing SwiftUI surfaces, import parsing, charts, or 3D visualization.

