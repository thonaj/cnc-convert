# CNC Convert — Vectric ↔ Carveco Bridge

Design specification and implementation plan for an automated bridge between **Vectric (VCarve/Aspire)** and **Carveco** CNC software ecosystems.

## Overview

A manifest-driven system that extracts toolpath strategies, material parameters, and layer information from Vectric projects and applies them to Carveco templates. Uses a C# MCP Server as the central orchestrator with a Lua gadget for Vectric extraction and FlaUI-based UI automation for Carveco.

## Status

**Design phase** — architecture specification complete. See `docs/architecture/` for details.

## Project Structure

```
cnc-convert/
├── docs/
│   └── architecture/
│       ├── 2026-06-10-cnc-bridge-design.md       # Full architecture spec
│       └── 2026-06-10-cnc-bridge-implementation.md # Implementation plan
└── README.md
```

## Tech Stack

- **Orchestrator:** C# MCP Server
- **Vectric Extraction:** Lua gadget
- **Carveco Automation:** FlaUI (UI automation)
- **Data Format:** JSON manifest
