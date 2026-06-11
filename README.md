# CNC Bridge — Vectric ↔ Carveco Automation

A manifest-driven bridge that extracts toolpath strategies from **Vectric (VCarve/Aspire)** projects and applies them to **Carveco** templates via UI automation.

## Architecture

```
Vectric (Lua Gadget) → manifest.json → C# MCP Orchestrator → FlaUI → Carveco
```

## Quick Start

1. **Install the Lua gadget** in Vectric (see `src/CncBridge.LuaGadget/README.md`)
   - Or use the deployment script: `.\scripts\deploy-lua-gadget.ps1`
2. **Configure** `appsettings.json` with your Carveco executable path
3. **Run the orchestrator** — it watches `data/inbox/` for manifests
4. **Export from Vectric** — the Lua gadget writes a manifest to the inbox
5. **Carveco is automated** — toolpaths are imported and calculated

## Project Structure

```
c:\Git\cnc-convert\
├── src\
│   ├── CncBridge.Orchestrator\     # C# MCP Server + FlaUI automation
│   ├── CncBridge.LuaGadget\        # Vectric extraction script
│   │   ├── export_bridge.lua       # Main Lua gadget (runs inside VCarve/Aspire)
│   │   ├── test/
│   │   │   └── test_export_bridge.lua  # Standalone test suite (mock Vectric API)
│   │   └── README.md               # Installation & usage guide
│   └── CncBridge.Tests\            # NUnit test project
├── data\
│   ├── inbox\                      # Watch folder for manifests
│   ├── archive\                    # Processed manifests
│   ├── failed\                     # Failed conversions
│   ├── templates\                  # Carveco .tpt template library
│   ├── materials\                  # Material definitions
│   └── logs\                       # Automation logs
├── docs\
│   ├── architecture\               # Design docs & implementation plans
│   ├── schemas\                    # JSON Schema + examples
│   └── references\                 # Mappings, UI maps, materials
├── scripts\
│   ├── deploy-lua-gadget.ps1       # Auto-deploy gadget to Vectric Gadgets folder
│   ├── install-service.ps1         # Register orchestrator as scheduled task
│   ├── uninstall-service.ps1       # Remove scheduled task
│   └── test-conversion.ps1         # End-to-end conversion test
└── README.md
```

## Tech Stack

- **Orchestrator:** .NET 9 / C# / MCP SDK
- **Automation:** FlaUI.UIA3 (Windows UI Automation)
- **Extraction:** Lua 5.2 (Vectric Gadget API)
- **Testing:** NUnit (C#), Lua (standalone test suite)
- **Data Contract:** JSON Schema (draft-07)

## Layer Naming Convention

For the Lua gadget to correctly identify toolpath strategies, name your Vectric layers using this convention:

```
<STRATEGY>_<PASS>_<DIAM>_<Description>
```

**Example:** `POCKET_ROUGH_6MM_BatteryHousing`

All 15 supported strategy codes are documented in `src/CncBridge.LuaGadget/README.md`.

## Testing

### Lua Gadget (standalone, no Vectric required)

```bash
# From the repo root
lua src/CncBridge.LuaGadget/test/test_export_bridge.lua
```

### C# Orchestrator

```bash
dotnet test src/CncBridge.Tests
```

## License

MIT


