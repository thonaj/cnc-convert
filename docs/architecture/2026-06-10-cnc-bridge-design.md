Vectric ↔ Carveco Bridge — Design Specification

**Date:** 2026-06-10
**Author:** Lead Systems Architect
**Status:** Draft
**Version:** 1.0

---

## 1. Executive Summary

This document defines the architecture for building an automated bridge between **Vectric (VCarve/Aspire)** and **Carveco** ecosystems. The bridge uses a **C# MCP (Model Context Protocol) Server** as the central orchestrator, a **Lua gadget** on the Vectric side for data extraction, and **FlaUI-based UI automation** to drive Carveco's toolpath template system.

**Core Principle:** The system is *manifest-driven* — a standardized JSON file (`manifest.json`) serves as the single source of truth that flows from Vectric → Orchestrator → Carveco, ensuring deterministic, auditable conversions.

---

## 2. System Architecture

```
┌─────────────────────────────────────────────────────────────────────┐
│                        VECTRIC ECOSYSTEM                            │
│  ┌──────────────────────────────────────────────────────────────┐   │
│  │  VCarve / Aspire                                            │   │
│  │  ┌──────────────────────┐  ┌──────────────────────────────┐ │   │
│  │  │  Lua Gadget          │  │  Project File (.crv/.crv3d)  │ │   │
│  │  │  (Extraction Script) │──▶  Layer Names                 │ │   │
│  │  │                      │  │  Toolpath Strategies         │ │   │
│  │  │  Output: manifest.json│  │  Material Parameters         │ │   │
│  │  └──────────────────────┘  └──────────────────────────────┘ │   │
│  └──────────────────────────────────────────────────────────────┘   │
└──────────────────────────┬──────────────────────────────────────────┘
                           │
                    ┌──────▼──────┐
                    │  INBOX/     │
                    │  manifest   │
                    │  .json      │
                    └──────┬──────┘
                           │
┌──────────────────────────▼──────────────────────────────────────────┐
│                    ORCHESTRATOR (C# MCP Server)                      │
│                                                                      │
│  ┌─────────────────┐  ┌─────────────────┐  ┌─────────────────────┐  │
│  │  File Watcher   │  │  Manifest       │  │  Session Manager    │  │
│  │  (FileSystem    │──▶  Parser &       │──▶  (Vectric + Carveco │  │
│  │   Watcher)      │  │  Validator      │  │   Process Mgmt)     │  │
│  └─────────────────┘  └─────────────────┘  └──────────┬──────────┘  │
│                                                        │             │
│  ┌─────────────────┐  ┌─────────────────┐  ┌──────────▼──────────┐  │
│  │  MCP Protocol   │  │  Logging &      │  │  FlaUI Automation   │  │
│  │  (Stdio/SSE)    │  │  Audit Trail    │  │  Engine             │  │
│  └─────────────────┘  └─────────────────┘  └─────────────────────┘  │
└──────────────────────────────────────────────────────────────────────┘
                           │
┌──────────────────────────▼──────────────────────────────────────────┐
│                       CARVECO ECOSYSTEM                              │
│  ┌──────────────────────────────────────────────────────────────┐   │
│  │  Carveco Maker / Pro                                        │   │
│  │  ┌──────────────────────┐  ┌──────────────────────────────┐ │   │
│  │  │  Toolpath Template   │  │  Batch Calculate             │ │   │
│  │  │  (.tpt) Import       │──▶  (Headless-ish Execution)    │ │   │
│  │  │  (Mapped from        │  │  Output: .art Project File │ │   │
│  │  │   manifest.json)     │  │                              │ │   │
│  │  └──────────────────────┘  └──────────────────────────────┘ │   │
│  └──────────────────────────────────────────────────────────────┘   │
└──────────────────────────────────────────────────────────────────────┘
```

### Data Flow (End-to-End)

1. **User** runs the Lua gadget inside Vectric (VCarve/Aspire)
2. **Lua gadget** extracts layer names, toolpath parameters, material settings → writes `manifest.json` to a watched inbox directory
3. **C# MCP Server** (running as a Windows service or CLI daemon) detects the new manifest via `FileSystemWatcher`
4. **Orchestrator** validates the manifest against a JSON Schema, resolves any missing defaults
5. **Orchestrator** launches Carveco (if not already running) via FlaUI
6. **FlaUI automation** navigates Carveco's UI to:
   - Import or map the `.tpt` template corresponding to each toolpath strategy
   - Apply material parameters from the manifest
   - Trigger Batch Calculate
7. **Carveco** generates the output .art project file with calculated toolpaths
8. **Orchestrator** logs the result, moves the manifest to an `archive/` or `failed/` directory, and reports status back via MCP

---

## 3. Phase 1: Standardization & Schema Design

**Goal:** Define the canonical data contract that all components will speak.

### 3.1 Deliverables

| Deliverable | Description |
|-------------|-------------|
| `manifest-schema.json` | JSON Schema (draft-07) for validation |
| `manifest.example.json` | Annotated example with all fields |
| `layer-strategy-mapping.csv` | Canonical mapping of Vectric layer naming conventions → Carveco `.tpt` templates |
| `material-library.json` | Shared material definitions (feeds/speeds/depths) |

### 3.2 Key Design Decisions

- **Layer naming convention:** Enforce a structured naming pattern in Vectric layers so the Lua gadget can parse strategy intent. Recommended pattern:
  ```
  <StrategyCode>_<PassType>_<ToolDiameter>_<Description>
  Example: POCKET_ROUGH_6MM_BatteryHousing
  ```
- **Strategy codes** are a controlled vocabulary (see schema below)
- **Material profiles** are stored in a shared JSON library so both Vectric and Carveco sides reference the same feeds/speeds
- **Version field** in the manifest enables forward/backward compatibility

---

## 4. Phase 2: Automation & RPA Layer

**Goal:** Build the FlaUI-based automation engine that drives Carveco programmatically.

### 4.1 Deliverables

| Deliverable | Description |
|-------------|-------------|
| `CarvecoAutomationEngine` | Core C# class wrapping FlaUI interactions |
| `WindowLocatorService` | Handles window discovery, focusing, and Session 0 isolation |
| `TemplateMapperService` | Maps manifest strategies → `.tpt` files and manages import |
| `BatchCalculateOrchestrator` | Drives the Batch Calculate workflow |
| `VectricSessionManager` | (Optional) Launches/manages Vectric if needed for re-export |

### 4.2 Automation Workflow (Detailed)

```
1. Orchestrator receives validated manifest
2. Launch Carveco (if not running) via Process.Start()
3. Wait for main window (timeout: 60s, poll: 500ms)
4. File → Open → navigate to the .crv3d project file
5. For each toolpath group in manifest:
   a. Select the layer in the toolpath tree
   b. Right-click → "Import Toolpath Template"
   c. File dialog → select the mapped .tpt file
   d. Confirm import
   e. Adjust any parameters (feeds/speeds/depths) from manifest
6. Trigger Batch Calculate
7. Wait for calculation to complete (poll for status bar / dialog)
8. Save output .art project file
9. Close Carveco (or leave open for next job)
10. Log results, archive manifest
```

---

## 5. Phase 3: MCP Server Integration

**Goal:** Wrap the automation engine in a standard MCP server so it can be consumed by AI agents, CI/CD pipelines, or CLI tools.

### 5.1 MCP Protocol Implementation

The server will implement the **Model Context Protocol** using the official C# SDK (`ModelContextProtocol` NuGet package). It will expose:

#### Tools

| Tool Name | Description | Inputs |
|-----------|-------------|--------|
| `convert_project` | Full end-to-end conversion | `manifestPath: string`, `options?: ConvertOptions` |
| `validate_manifest` | Validate a manifest without executing | `manifestPath: string` |
| `get_status` | Check orchestrator health and queue depth | — |
| `list_templates` | List available Carveco `.tpt` templates | `filter?: string` |
| `get_template_mapping` | Show the strategy→template mapping table | — |

#### Resources

| Resource URI | Description |
|--------------|-------------|
| `manifest://{jobId}` | Retrieve a processed manifest by job ID |
| `logs://{jobId}` | Retrieve automation logs for a specific job |
| `templates://` | List all registered `.tpt` templates |

#### Prompts

| Prompt | Description |
|--------|-------------|
| `analyze_manifest` | AI-assisted analysis of a manifest before conversion |
| `debug_automation` | Guided debugging for failed automation runs |

### 5.2 Transport

- **Primary:** `stdio` transport (for local AI agent integration)
- **Secondary:** `SSE` (Server-Sent Events) over HTTP for remote/CI access

---

## 6. Directory Structure

```
c:\cnc-bridge\
├── README.md
├── LICENSE
│
├── src\
│   ├── CncBridge.Orchestrator\         # Main C# MCP Server project
│   │   ├── CncBridge.Orchestrator.csproj
│   │   ├── Program.cs
│   │   ├── appsettings.json
│   │   ├── appsettings.Development.json
│   │   │
│   │   ├── Mcp\                        # MCP protocol layer
│   │   │   ├── CncBridgeMcpServer.cs
│   │   │   ├── Tools\
│   │   │   │   ├── ConvertProjectTool.cs
│   │   │   │   ├── ValidateManifestTool.cs
│   │   │   │   ├── GetStatusTool.cs
│   │   │   │   ├── ListTemplatesTool.cs
│   │   │   │   └── GetTemplateMappingTool.cs
│   │   │   ├── Resources\
│   │   │   │   ├── ManifestResource.cs
│   │   │   │   ├── LogsResource.cs
│   │   │   │   └── TemplatesResource.cs
│   │   │   └── Prompts\
│   │   │       ├── AnalyzeManifestPrompt.cs
│   │   │       └── DebugAutomationPrompt.cs
│   │   │
│   │   ├── Automation\                 # RPA / UI Automation layer
│   │   │   ├── CarvecoAutomationEngine.cs
│   │   │   ├── WindowLocatorService.cs
│   │   │   ├── TemplateMapperService.cs
│   │   │   ├── BatchCalculateOrchestrator.cs
│   │   │   └── VectricSessionManager.cs
│   │   │
│   │   ├── Manifest\                   # Manifest processing
│   │   │   ├── Models\
│   │   │   │   ├── Manifest.cs
│   │   │   │   ├── ToolpathGroup.cs
│   │   │   │   ├── MaterialSettings.cs
│   │   │   │   └── MachineSettings.cs
│   │   │   ├── Validation\
│   │   │   │   ├── ManifestValidator.cs
│   │   │   │   └── manifest-schema.json
│   │   │   └── Parsing\
│   │   │       ├── ManifestParser.cs
│   │   │       └── DefaultResolver.cs
│   │   │
│   │   ├── FileSystem\
│   │   │   ├── InboxWatcherService.cs
│   │   │   └── FileManager.cs
│   │   │
│   │   ├── Configuration\
│   │   │   ├── BridgeConfiguration.cs
│   │   │   ├── TemplateMappingStore.cs
│   │   │   └── MaterialLibraryStore.cs
│   │   │
│   │   ├── Logging\
│   │   │   ├── AutomationLogger.cs
│   │   │   └── AuditTrailStore.cs
│   │   │
│   │   └── Common\
│   │       ├── RetryPolicy.cs
│   │       ├── TimeoutHelper.cs
│   │       └── ProcessGuard.cs
│   │
│   ├── CncBridge.LuaGadget\            # Vectric-side Lua extraction script
│   │   ├── export_bridge.lua
│   │   ├── README.md
│   │   └── test\
│   │       └── test_export_bridge.lua
│   │
│   └── CncBridge.Tests\                # Test project
│       ├── CncBridge.Tests.csproj
│       ├── Manifest\
│       │   ├── ManifestParserTests.cs
│       │   └── ManifestValidatorTests.cs
│       ├── Automation\
│       │   ├── CarvecoAutomationEngineTests.cs
│       │   └── TemplateMapperServiceTests.cs
│       ├── Mcp\
│       │   ├── ConvertProjectToolTests.cs
│       │   └── McpServerIntegrationTests.cs
│       └── Fixtures\
│           ├── manifests\
│           │   ├── valid_full.json
│           │   ├── valid_minimal.json
│           │   └── invalid_missing_fields.json
│           └── templates\
│               └── sample_pocket.tpt
│
├── data\
│   ├── inbox\
│   ├── archive\
│   ├── failed\
│   ├── templates\
│   ├── materials\
│   └── logs\
│
├── docs\
│   ├── schemas\
│   │   ├── manifest-schema.json
│   │   └── manifest.example.json
│   ├── references\
│   │   ├── layer-strategy-mapping.csv
│   │   ├── material-library.json
│   │   └── carveco-ui-map.md
│   └── user-guide.md
│
├── scripts\
│   ├── install-service.ps1
│   ├── uninstall-service.ps1
│   ├── deploy-lua-gadget.ps1
│   └── test-conversion.ps1
│
└── .gitignore
```

---

## 7. Manifest Schema

### 7.1 JSON Schema (`manifest-schema.json`)

```json
{
  "$schema": "https://json-schema.org/draft-07/schema#",
  "$id": "https://cnc-bridge.local/schemas/manifest.json",
  "title": "CNC Bridge Manifest",
  "description": "Canonical data contract between Vectric and Carveco ecosystems",
  "type": "object",
  "required": [
    "manifestVersion",
    "sourceApplication",
    "jobInfo",
    "material",
    "toolpathGroups"
  ],
  "properties": {
    "manifestVersion": {
      "type": "string",
      "description": "Semantic version of the manifest schema",
      "enum": ["1.0.0"]
    },
    "sourceApplication": {
      "type": "object",
      "description": "Identifies the originating application",
      "required": ["name", "version", "projectFile"],
      "properties": {
        "name": {
          "type": "string",
          "enum": ["VCarve Pro", "VCarve Desktop", "Aspire", "Carveco Maker", "Carveco Pro"]
        },
        "version": {
          "type": "string",
          "description": "Application version string",
          "example": "11.5"
        },
        "projectFile": {
          "type": "string",
          "description": "Absolute or relative path to the source project file",
          "example": "C:\\Projects\\signage\\signboard.crv3d"
        }
      }
    },
    "jobInfo": {
      "type": "object",
      "description": "Job-level metadata",
      "required": ["jobName", "units", "createdAt"],
      "properties": {
        "jobName": {
          "type": "string",
          "description": "Human-readable job identifier",
          "example": "Battery Housing - Rev 3"
        },
        "units": {
          "type": "string",
          "enum": ["mm", "inch"]
        },
        "createdAt": {
          "type": "string",
          "format": "date-time",
          "description": "ISO 8601 timestamp of manifest creation"
        },
        "notes": {
          "type": "string",
          "description": "Optional user notes"
        }
      }
    },
    "material": {
      "type": "object",
      "description": "Material and stock definition",
      "required": ["materialName", "thickness", "width", "height"],
      "properties": {
        "materialName": {
          "type": "string",
          "description": "Material identifier (references material-library.json)",
          "example": "HDPE_12mm"
        },
        "thickness": {
          "type": "number",
          "description": "Material thickness in job units",
          "example": 12.0
        },
        "width": {
          "type": "number",
          "description": "Stock width in job units",
          "example": 600.0
        },
        "height": {
          "type": "number",
          "description": "Stock height in job units",
          "example": 900.0
        },
        "feedRate": {
          "type": "number",
          "description": "Default feed rate (units/min), overridable per toolpath"
        },
        "plungeRate": {
          "type": "number",
          "description": "Default plunge rate (units/min), overridable per toolpath"
        },
        "spindleSpeed": {
          "type": "integer",
          "description": "Default spindle speed (RPM), overridable per toolpath"
        },
        "passDepth": {
          "type": "number",
          "description": "Default pass depth in job units"
        },
        "stepover": {
          "type": "number",
          "description": "Default stepover as percentage (0.0 - 1.0)"
        }
      }
    },
    "machine": {
      "type": "object",
      "description": "Machine-specific settings (optional, can be set in Carveco)",
      "properties": {
        "machineName": {
          "type": "string",
          "example": "ShopBot PRSAlpha 96x48"
        },
        "postProcessor": {
          "type": "string",
          "description": "Post-processor file name",
          "example": "ShopBot_inch.pp"
        },
        "safeZ": {
          "type": "number",
          "description": "Safe Z height in job units"
        },
        "homePosition": {
          "type": "object",
          "properties": {
            "x": { "type": "number" },
            "y": { "type": "number" },
            "z": { "type": "number" }
          }
        }
      }
    },
    "toolpathGroups": {
      "type": "array",
      "description": "Ordered list of toolpath groups to apply",
      "minItems": 1,
      "items": {
        "$ref": "#/definitions/ToolpathGroup"
      }
    }
  },
  "definitions": {
    "ToolpathGroup": {
      "type": "object",
      "required": ["layerName", "strategyCode", "tool"],
      "properties": {
        "layerName": {
          "type": "string",
          "description": "Original Vectric layer name (may encode strategy)",
          "example": "POCKET_ROUGH_6MM_BatteryHousing"
        },
        "strategyCode": {
          "type": "string",
          "description": "Canonical strategy identifier",
          "enum": [
            "POCKET", "POCKET_ROUGH", "POCKET_FINISH",
            "PROFILE_ON", "PROFILE_INSIDE", "PROFILE_OUTSIDE",
            "V_CARVE", "DRILL", "RAMP",
            "ENGRAVING", "TEXTURE", "FLUTE",
            "MORTISE", "DOVETAIL", "INLAY"
          ]
        },
        "description": {
          "type": "string",
          "description": "Human-readable description of this toolpath group"
        },
        "enabled": {
          "type": "boolean",
          "default": true
        },
        "tool": {
          "type": "object",
          "required": ["name", "diameter"],
          "properties": {
            "name": {
              "type": "string",
              "description": "Tool name as defined in the tool database",
              "example": "6mm End Mill"
            },
            "diameter": {
              "type": "number",
              "description": "Tool diameter in job units",
              "example": 6.0
            },
            "toolNumber": {
              "type": "integer",
              "description": "ATC tool number (if applicable)"
            },
            "type": {
              "type": "string",
              "enum": ["end_mill", "ball_nose", "v_bit", "drill", "engraving"],
              "description": "Tool geometry type"
            },
            "angle": {
              "type": "number",
              "description": "V-bit angle in degrees (for v_bit type only)"
            },
            "feedRate": {
              "type": "number",
              "description": "Override feed rate for this toolpath"
            },
            "plungeRate": {
              "type": "number",
              "description": "Override plunge rate for this toolpath"
            },
            "spindleSpeed": {
              "type": "integer",
              "description": "Override spindle speed (RPM)"
            }
          }
        },
        "parameters": {
          "type": "object",
          "description": "Strategy-specific parameters",
          "properties": {
            "passDepth": {
              "type": "number",
              "description": "Depth per pass in job units"
            },
            "stepover": {
              "type": "number",
              "description": "Stepover as percentage (0.0 - 1.0)"
            },
            "flatAreaClearance": {
              "type": "boolean",
              "description": "Enable flat area clearance (for 3D strategies)"
            },
            "roughingOffset": {
              "type": "number",
              "description": "Roughing offset in job units"
            },
            "finishAllowance": {
              "type": "number",
              "description": "Finish allowance in job units"
            },
            "rampAngle": {
              "type": "number",
              "description": "Ramp angle in degrees"
            },
            "leadIn": {
              "type": "object",
              "properties": {
                "type": {
                  "type": "string",
                  "enum": ["none", "arc", "line", "helix"]
                },
                "length": { "type": "number" },
                "angle": { "type": "number" }
              }
            },
            "leadOut": {
              "type": "object",
              "properties": {
                "type": {
                  "type": "string",
                  "enum": ["none", "arc", "line"]
                },
                "length": { "type": "number" },
                "angle": { "type": "number" }
              }
            },
            "tabs": {
              "type": "object",
              "properties": {
                "enabled": { "type": "boolean" },
                "width": { "type": "number" },
                "height": { "type": "number" },
                "spacing": { "type": "number" }
              }
            }
          }
        },
        "templateFile": {
          "type": "string",
          "description": "Explicit Carveco .tpt template file to use (overrides strategy→template mapping)",
          "example": "Pocket_6mm_EndMill.tpt"
        },
        "order": {
          "type": "integer",
          "description": "Execution order (1-based). Lower numbers execute first.",
          "minimum": 1
        }
      }
    }
  }
}
```

### 7.2 Example Manifest

```json
{
  "manifestVersion": "1.0.0",
  "sourceApplication": {
    "name": "VCarve Pro",
    "version": "11.5",
    "projectFile": "C:\\Projects\\signage\\signboard.crv3d"
  },
  "jobInfo": {
    "jobName": "Signboard - Main Street",
    "units": "mm",
    "createdAt": "2026-06-10T09:30:00Z",
    "notes": "Double-sided sign with pocket lettering"
  },
  "material": {
    "materialName": "HDPE_12mm",
    "thickness": 12.0,
    "width": 600.0,
    "height": 400.0,
    "feedRate": 2000.0,
    "plungeRate": 800.0,
    "spindleSpeed": 18000,
    "passDepth": 3.0,
    "stepover": 0.4
  },
  "machine": {
    "machineName": "ShopBot PRSAlpha 96x48",
    "postProcessor": "ShopBot_inch.pp",
    "safeZ": 25.0,
    "homePosition": { "x": 0, "y": 0, "z": 0 }
  },
  "toolpathGroups": [
    {
      "layerName": "POCKET_ROUGH_6MM_BatteryHousing",
      "strategyCode": "POCKET_ROUGH",
      "description": "Rough out battery housing pocket",
      "enabled": true,
      "order": 1,
      "tool": {
        "name": "6mm End Mill",
        "diameter": 6.0,
        "toolNumber": 1,
        "type": "end_mill",
        "feedRate": 2200.0,
        "plungeRate": 600.0,
        "spindleSpeed": 18000
      },
      "parameters": {
        "passDepth": 3.0,
        "stepover": 0.4,
        "finishAllowance": 0.5
      }
    },
    {
      "layerName": "POCKET_FINISH_6MM_BatteryHousing",
      "strategyCode": "POCKET_FINISH",
      "description": "Finish pass battery housing pocket",
      "enabled": true,
      "order": 2,
      "tool": {
        "name": "6mm End Mill",
        "diameter": 6.0,
        "toolNumber": 1,
        "type": "end_mill",
        "feedRate": 1800.0,
        "plungeRate": 500.0,
        "spindleSpeed": 18000
      },
      "parameters": {
        "passDepth": 1.0,
        "stepover": 0.2
      }
    },
    {
      "layerName": "PROFILE_OUTSIDE_6MM_OuterShape",
      "strategyCode": "PROFILE_OUTSIDE",
      "description": "Cut out outer shape",
      "enabled": true,
      "order": 3,
      "tool": {
        "name": "6mm End Mill",
        "diameter": 6.0,
        "toolNumber": 1,
        "type": "end_mill"
      },
      "parameters": {
        "passDepth": 3.0,
        "tabs": {
          "enabled": true,
          "width": 3.0,
          "height": 1.0,
          "spacing": 50.0
        }
      }
    }
  ]
}
```

---

## 8. Technical Bottlenecks & Mitigations

### 8.1 Session 0 Isolation (Windows Service)

| Risk | The MCP server running as a Windows service (Session 0) cannot interact with the user's desktop (Session 1+). FlaUI requires a visible interactive session to drive UI automation. |
|------|------|
| **Severity** | **Critical** — will cause silent failures |
| **Mitigation** | Run the orchestrator as a **user-level background process** (not a service), launched via the user's startup folder or a scheduled task triggered at logon. If service mode is required, split the architecture: a lightweight Windows service handles file watching and MCP protocol, while a **user-session agent** (launched via `schtasks /ru "USERNAME" /it`) handles the FlaUI automation. Communication between the two via named pipe or localhost HTTP. |

### 8.2 Window Focusing & UI State

| Risk | Carveco windows may be minimized, obscured, or in an unexpected state. FlaUI operations on hidden elements will fail. |
|------|------|
| **Severity** | **High** |
| **Mitigation** | 1. Implement a `WindowLocatorService` with retry logic (3 attempts, exponential backoff). 2. Use `SetForegroundWindow` Win32 API to force-focus the target window. 3. Before each UI interaction, verify the element exists and is enabled. 4. Take screenshots on failure for debugging. 5. Maintain a known-good UI state machine — if state is unexpected, attempt to reset (close dialogs, return to main window). |

### 8.3 Template Dependency (.tpt)

| Risk | Carveco's `.tpt` templates must exactly match the tooling and strategies expected by the manifest. Missing or mismatched templates will cause automation failures. |
|------|------|
| **Severity** | **High** |
| **Mitigation** | 1. Maintain a **version-controlled library** of `.tpt` templates in `data/templates/`. 2. The `TemplateMapperService` performs a pre-flight check: for each strategy in the manifest, verify the corresponding `.tpt` exists before starting automation. 3. Provide a `validate_manifest` MCP tool that checks template availability without executing. 4. Allow explicit `templateFile` override in the manifest for non-standard mappings. |

### 8.4 Carveco Version Drift

| Risk | Carveco UI updates (new versions) may change element IDs, menu structures, or dialog flows, breaking FlaUI selectors. |
|------|------|
| **Severity** | **Medium** |
| **Mitigation** | 1. Maintain a `carveco-ui-map.md` document that catalogs all UI element selectors per Carveco version. 2. Abstract all selectors into a configuration file (`appsettings.json` section) rather than hardcoding. 3. Implement a **UI smoke test** that runs on startup to verify critical elements are findable. 4. Version the template library alongside Carveco versions. |

### 8.5 Concurrent Job Queueing

| Risk | Multiple manifests arriving simultaneously could cause race conditions in Carveco (only one instance can run at a time). |
|------|------|
| **Severity** | **Medium** |
| **Mitigation** | 1. Implement a **single-threaded job queue** in the orchestrator. 2. Use a `processing.lock` file in the inbox to signal active processing. 3. Queue depth is exposed via the `get_status` MCP tool. 4. Failed jobs are moved to `failed/` with error logs, not retried automatically (to avoid infinite loops). |

### 8.6 Lua Gadget Compatibility

| Risk | Vectric's Lua API may differ between VCarve and Aspire, or across versions. The Trial/Desktop edition may have a restricted API surface compared to VCarve Pro or Aspire. |
|------|------|
| **Severity** | **Medium** |
| **Mitigation** | 1. **Trial/Desktop edition is fully sufficient for development and testing.** Vectric's Lua API is consistent across all editions (Desktop, Pro, Aspire) — the differences are in feature availability (e.g., number of toolpaths, 3D modeling), not in the Lua scripting interface. The `Job` and `Toolpath` API objects used for extraction are available in all editions. 2. The Lua gadget should target the **lowest common denominator** API surface. 3. Test against VCarve Desktop 12.0 (Trial) for development, then validate against VCarve Pro and Aspire before production deployment. 4. Include version detection in the Lua script and log warnings for untested versions. 5. The manifest's `sourceApplication.version` field enables the orchestrator to apply version-specific workarounds. |

### 8.7 Error Recovery & Idempotency

| Risk | A crash mid-conversion leaves Carveco in an inconsistent state. |
|------|------|
| **Severity** | **Medium** |
| **Mitigation** | 1. Each conversion step logs progress to the audit trail. 2. On restart, the orchestrator checks for stale `.processing` files and prompts for manual cleanup. 3. Carveco is force-closed and relaunched on failure recovery. 4. Manifests are **not** deleted from inbox until successful completion — they are moved to `archive/` only on success. |

---

## 9. Testing Strategy

### 9.1 Unit Tests (C#)

| Test Suite | Focus |
|------------|-------|
| `ManifestParserTests` | Parsing valid/invalid JSON, field extraction, default resolution |
| `ManifestValidatorTests` | JSON Schema validation, required field checks, enum validation |
| `TemplateMapperServiceTests` | Strategy→template resolution, fallback logic, missing template handling |
| `ConvertProjectToolTests` | MCP tool input parsing, response formatting |

### 9.2 Integration Tests

| Test Suite | Focus |
|------------|-------|
| `McpServerIntegrationTests` | Full MCP protocol flow (stdio transport), tool invocation, resource access |
| `CarvecoAutomationEngineTests` | Mocked FlaUI interactions, window locator, retry logic |

### 9.3 End-to-End Tests

| Test | Description |
|------|-------------|
| `test-conversion.ps1` | PowerShell script that places a known manifest in inbox, waits for processing, verifies output |
| Lua gadget test | Run Lua script against a known Vectric project, verify manifest output matches expected |

### 9.4 UI Smoke Tests

| Test | Description |
|------|-------------|
| Carveco element discovery | On orchestrator startup, verify all critical UI elements are findable |
| Template pre-flight | Verify all registered `.tpt` files exist and are loadable |

---

## 10. Appendix: Glossary

| Term | Definition |
|------|------------|
| **MCP** | Model Context Protocol — an open protocol for AI-agent tool integration |
| **FlaUI** | .NET library for Windows UI Automation (UIA2 and UIA3) |
| **.tpt** | Carveco Toolpath Template file format |
| **Manifest** | The canonical JSON data contract (`manifest.json`) |
| **Gadget** | Vectric's term for Lua-based scripting extensions |
| **Batch Calculate** | Carveco feature to calculate all toolpaths in a project at once |
| **Session 0** | The non-interactive Windows session where services run |
| **Strategy Code** | Canonical identifier for a toolpath strategy (e.g., `POCKET`, `PROFILE_OUTSIDE`) |
