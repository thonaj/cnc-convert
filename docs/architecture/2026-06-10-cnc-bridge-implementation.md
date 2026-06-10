# Vectric ↔ Carveco Bridge — Implementation Plan

**Date:** 2026-06-10
**Goal:** Build an automated bridge between Vectric (VCarve/Aspire) and Carveco ecosystems using a C# MCP Server and FlaUI-based RPA.
**Architecture:** Manifest-driven JSON data contract → C# MCP Orchestrator → FlaUI automation → Carveco Toolpath Templates
**Tech Stack:** .NET 9 / C# / FlaUI / Lua 5.2 (Vectric) / JSON Schema / MCP SDK

---

## Phase 1: Standardization & Schema Design

### Task 1.1: Project Scaffolding & Directory Structure

**Files:**
- Create: `c:\cnc-bridge\README.md`
- Create: `c:\cnc-bridge\LICENSE`
- Create: `c:\cnc-bridge\.gitignore`
- Create: `c:\cnc-bridge\data\inbox\`
- Create: `c:\cnc-bridge\data\archive\`
- Create: `c:\cnc-bridge\data\failed\`
- Create: `c:\cnc-bridge\data\templates\`
- Create: `c:\cnc-bridge\data\materials\`
- Create: `c:\cnc-bridge\data\logs\`
- Create: `c:\cnc-bridge\scripts\`

- [ ] **Step 1: Create root directory structure**
- [ ] **Step 2: Create .gitignore with .NET + Lua + JSON patterns**
- [ ] **Step 3: Create README.md with project overview**
- [ ] **Step 4: Commit**

### Task 1.2: Manifest JSON Schema

**Files:**
- Create: `docs/schemas/manifest-schema.json`
- Create: `docs/schemas/manifest.example.json`

- [ ] **Step 1: Write the JSON Schema (draft-07) with all required fields:**
  - `manifestVersion` (enum: "1.0.0")
  - `sourceApplication` (name, version, projectFile)
  - `jobInfo` (jobName, units, createdAt)
  - `material` (materialName, thickness, width, height, feeds/speeds)
  - `machine` (optional: machineName, postProcessor, safeZ, homePosition)
  - `toolpathGroups` (array of ToolpathGroup with layerName, strategyCode, tool, parameters)
  - Strategy codes enum: POCKET, POCKET_ROUGH, POCKET_FINISH, PROFILE_ON, PROFILE_INSIDE, PROFILE_OUTSIDE, V_CARVE, DRILL, RAMP, ENGRAVING, TEXTURE, FLUTE, MORTISE, DOVETAIL, INLAY
- [ ] **Step 2: Write a fully-annotated example manifest with 3 toolpath groups (rough, finish, profile)**
- [ ] **Step 3: Validate the schema against the example using a JSON Schema validator**
- [ ] **Step 4: Commit**

### Task 1.3: Layer Strategy Mapping & Material Library

**Files:**
- Create: `docs/references/layer-strategy-mapping.csv`
- Create: `docs/references/material-library.json`

- [ ] **Step 1: Create CSV mapping Vectric layer naming patterns → Carveco .tpt templates**
  - Columns: StrategyCode, VectricLayerPattern, CarvecoTemplateName, Notes
  - Rows for all 15 strategy codes
- [ ] **Step 2: Create material-library.json with 5 reference materials (HDPE_12mm, Plywood_18mm, MDF_6mm, Acrylic_6mm, Aluminum_3mm)**
  - Each material includes: feedRate, plungeRate, spindleSpeed, passDepth, stepover
- [ ] **Step 3: Commit**

---

## Phase 2: Automation & RPA Layer

### Task 2.1: .NET Solution & Project Setup

**Files:**
- Create: `src/CncBridge.sln`
- Create: `src/CncBridge.Orchestrator/CncBridge.Orchestrator.csproj`
- Create: `src/CncBridge.Orchestrator/Program.cs`
- Create: `src/CncBridge.Orchestrator/appsettings.json`
- Create: `src/CncBridge.Orchestrator/appsettings.Development.json`
- Create: `src/CncBridge.Tests/CncBridge.Tests.csproj`

- [ ] **Step 1: Create solution with `dotnet new sln`**
- [ ] **Step 2: Create Orchestrator project (`dotnet new console`), target .NET 9**
- [ ] **Step 3: Add NuGet packages: FlaUI.UIA3, Microsoft.Extensions.Hosting, Microsoft.Extensions.Configuration.Json, Serilog**
- [ ] **Step 4: Create Test project (`dotnet new xunit`)**
- [ ] **Step 5: Add solution references**
- [ ] **Step 6: Write Program.cs with Host.CreateDefaultBuilder setup, configure Serilog**
- [ ] **Step 7: Write appsettings.json with: inbox path, carveco executable path, template directory, timeouts**
- [ ] **Step 8: Build and verify both projects compile**
- [ ] **Step 9: Commit**

### Task 2.2: Manifest Models & Parsing

**Files:**
- Create: `src/CncBridge.Orchestrator/Manifest/Models/Manifest.cs`
- Create: `src/CncBridge.Orchestrator/Manifest/Models/ToolpathGroup.cs`
- Create: `src/CncBridge.Orchestrator/Manifest/Models/MaterialSettings.cs`
- Create: `src/CncBridge.Orchestrator/Manifest/Models/MachineSettings.cs`
- Create: `src/CncBridge.Orchestrator/Manifest/Parsing/ManifestParser.cs`
- Create: `src/CncBridge.Orchestrator/Manifest/Parsing/DefaultResolver.cs`
- Create: `src/CncBridge.Orchestrator/Manifest/Validation/ManifestValidator.cs`
- Create: `src/CncBridge.Tests/Manifest/ManifestParserTests.cs`
- Create: `src/CncBridge.Tests/Manifest/ManifestValidatorTests.cs`
- Create: `src/CncBridge.Tests/Fixtures/manifests/valid_full.json`
- Create: `src/CncBridge.Tests/Fixtures/manifests/valid_minimal.json`
- Create: `src/CncBridge.Tests/Fixtures/manifests/invalid_missing_fields.json`

- [ ] **Step 1: Write the failing test — ManifestParserTests: Parse_ValidFullJson_ReturnsPopulatedManifest**
- [ ] **Step 2: Run test to verify it fails (RED)**
- [ ] **Step 3: Write Manifest.cs POCO with System.Text.Json attributes matching the schema**
- [ ] **Step 4: Write ToolpathGroup.cs, MaterialSettings.cs, MachineSettings.cs POCOs**
- [ ] **Step 5: Write ManifestParser.cs with JsonSerializer.Deserialize + error handling**
- [ ] **Step 6: Run test to verify it passes (GREEN)**
- [ ] **Step 7: Write the failing test — ManifestValidatorTests: Validate_ValidManifest_ReturnsNoErrors**
- [ ] **Step 8: Run test to verify it fails (RED)**
- [ ] **Step 9: Write ManifestValidator.cs using JsonSchema.NET or manual validation**
- [ ] **Step 10: Write DefaultResolver.cs to apply defaults for optional fields**
- [ ] **Step 11: Run test to verify it passes (GREEN)**
- [ ] **Step 12: Write test fixtures (valid_full.json, valid_minimal.json, invalid_missing_fields.json)**
- [ ] **Step 13: Write additional tests for edge cases (null fields, empty arrays, unknown strategy codes)**
- [ ] **Step 14: Commit**

### Task 2.3: File System Watcher

**Files:**
- Create: `src/CncBridge.Orchestrator/FileSystem/InboxWatcherService.cs`
- Create: `src/CncBridge.Orchestrator/FileSystem/FileManager.cs`
- Create: `src/CncBridge.Tests/FileSystem/InboxWatcherServiceTests.cs`

- [ ] **Step 1: Write the failing test — InboxWatcherService: OnManifestCreated_RaisesEvent**
- [ ] **Step 2: Run test to verify it fails (RED)**
- [ ] **Step 3: Write InboxWatcherService.cs using FileSystemWatcher, filter for *.json**
  - Debounce timer (500ms) to handle partial writes
  - Only process files named "manifest.json"
  - Move to processing.lock state
- [ ] **Step 4: Write FileManager.cs with MoveToArchive(), MoveToFailed() methods**
- [ ] **Step 5: Run test to verify it passes (GREEN)**
- [ ] **Step 6: Register InboxWatcherService as a BackgroundService in DI**
- [ ] **Step 7: Commit**

### Task 2.4: Window Locator Service

**Files:**
- Create: `src/CncBridge.Orchestrator/Automation/WindowLocatorService.cs`
- Create: `src/CncBridge.Orchestrator/Common/RetryPolicy.cs`
- Create: `src/CncBridge.Orchestrator/Common/TimeoutHelper.cs`
- Create: `src/CncBridge.Tests/Automation/WindowLocatorServiceTests.cs`

- [ ] **Step 1: Write the failing test — WindowLocatorService: FindAndFocusWindow_RetriesOnFailure**
- [ ] **Step 2: Run test to verify it fails (RED)**
- [ ] **Step 3: Write WindowLocatorService.cs:**
  - Uses FlaUI.UIA3 to find Carveco window by title pattern
  - Implements SetForegroundWindow via P/Invoke
  - Retry with exponential backoff (3 attempts: 1s, 2s, 4s)
  - Screenshot capture on failure
- [ ] **Step 4: Write RetryPolicy.cs with generic retry logic**
- [ ] **Step 5: Write TimeoutHelper.cs with CancellationTokenSource management**
- [ ] **Step 6: Run test to verify it passes (GREEN)**
- [ ] **Step 7: Commit**

### Task 2.5: Template Mapper Service

**Files:**
- Create: `src/CncBridge.Orchestrator/Automation/TemplateMapperService.cs`
- Create: `src/CncBridge.Orchestrator/Configuration/TemplateMappingStore.cs`
- Create: `src/CncBridge.Tests/Automation/TemplateMapperServiceTests.cs`
- Create: `src/CncBridge.Tests/Fixtures/templates/sample_pocket.tpt`

- [ ] **Step 1: Write the failing test — TemplateMapperService: ResolveTemplate_ForPocketStrategy_ReturnsTemplatePath**
- [ ] **Step 2: Run test to verify it fails (RED)**
- [ ] **Step 3: Write TemplateMappingStore.cs that loads layer-strategy-mapping.csv at startup**
- [ ] **Step 4: Write TemplateMapperService.cs:**
  - Resolve strategyCode → .tpt file path
  - Support explicit templateFile override from manifest
  - Pre-flight check: verify .tpt file exists on disk
  - Fallback to default template if strategy not found
- [ ] **Step 5: Create a minimal sample_pocket.tpt fixture for testing**
- [ ] **Step 6: Run test to verify it passes (GREEN)**
- [ ] **Step 7: Write additional tests for missing template, explicit override, unknown strategy**
- [ ] **Step 8: Commit**

### Task 2.6: Carveco Automation Engine (Core)

**Files:**
- Create: `src/CncBridge.Orchestrator/Automation/CarvecoAutomationEngine.cs`
- Create: `src/CncBridge.Orchestrator/Automation/BatchCalculateOrchestrator.cs`
- Create: `src/CncBridge.Orchestrator/Common/ProcessGuard.cs`
- Create: `src/CncBridge.Tests/Automation/CarvecoAutomationEngineTests.cs`

- [ ] **Step 1: Write the failing test — CarvecoAutomationEngine: LaunchCarveco_ProcessStarted**
- [ ] **Step 2: Run test to verify it fails (RED)**
- [ ] **Step 3: Write CarvecoAutomationEngine.cs:**
  - Launch Carveco via Process.Start() with path from config
  - Wait for main window (WindowLocatorService, 60s timeout)
  - File → Open → navigate to project file
  - For each toolpath group: select layer → import .tpt → apply parameters
  - Trigger Batch Calculate
  - Wait for completion
  - Save output
- [ ] **Step 4: Write BatchCalculateOrchestrator.cs:**
  - Locate Batch Calculate button via FlaUI
  - Click and wait for progress dialog
  - Poll for completion (status bar text or dialog close)
  - Handle errors (toolpath calculation failures)
- [ ] **Step 5: Write ProcessGuard.cs for clean process lifecycle management**
- [ ] **Step 6: Run test to verify it passes (GREEN)**
- [ ] **Step 7: Commit**

### Task 2.7: Lua Gadget (Vectric Extraction Script)

**Files:**
- Create: `src/CncBridge.LuaGadget/export_bridge.lua`
- Create: `src/CncBridge.LuaGadget/README.md`
- Create: `src/CncBridge.LuaGadget/test/test_export_bridge.lua`
- Create: `scripts/deploy-lua-gadget.ps1`

- [ ] **Step 1: Write export_bridge.lua:**
  - Detect Vectric version via API
  - Iterate all layers, extract: layer name, toolpath strategy, tool info
  - Extract material settings (stock size, material type)
  - Extract machine settings (post-processor, safe Z)
  - Build manifest JSON structure
  - Write to configured inbox path (configurable via variable at top of script)
  - Handle errors gracefully (try/catch, log to Vectric message window)
- [ ] **Step 2: Write test_export_bridge.lua with mock data to verify JSON output structure**
- [ ] **Step 3: Write README.md with installation instructions:**
  - Copy to Vectric Gadgets folder
  - Configure inbox path
  - Run from Gadgets menu
- [ ] **Step 4: Write deploy-lua-gadget.ps1 that copies the script to Vectric's Gadgets directory**
- [ ] **Step 5: Commit**

### Task 2.8: Logging & Audit Trail

**Files:**
- Create: `src/CncBridge.Orchestrator/Logging/AutomationLogger.cs`
- Create: `src/CncBridge.Orchestrator/Logging/AuditTrailStore.cs`

- [ ] **Step 1: Write AutomationLogger.cs wrapping Serilog with structured logging:**
  - Log levels: Debug (FlaUI interactions), Info (conversion steps), Warning (retries), Error (failures)
  - Include JobId, ManifestVersion, StrategyCode in every log entry
  - Separate log file per day
- [ ] **Step 2: Write AuditTrailStore.cs:**
  - JSON audit trail per job: start time, each step with timestamp, result, error details
  - Saved alongside manifest in archive/failed directories
- [ ] **Step 3: Integrate logging into CarvecoAutomationEngine**
- [ ] **Step 4: Commit**

---

## Phase 3: MCP Server Integration

### Task 3.1: MCP Server Core

**Files:**
- Create: `src/CncBridge.Orchestrator/Mcp/CncBridgeMcpServer.cs`
- Create: `src/CncBridge.Orchestrator/Configuration/BridgeConfiguration.cs`
- Create: `src/CncBridge.Orchestrator/Configuration/MaterialLibraryStore.cs`

- [ ] **Step 1: Add MCP SDK NuGet package (`ModelContextProtocol`)**
- [ ] **Step 2: Write BridgeConfiguration.cs — strongly-typed config class bound to appsettings.json**
- [ ] **Step 3: Write MaterialLibraryStore.cs — loads material-library.json at startup**
- [ ] **Step 4: Write CncBridgeMcpServer.cs:**
  - Initialize MCP server with stdio transport
  - Register all tools, resources, prompts
  - Handle JSON-RPC messages
  - Graceful shutdown on SIGTERM/Ctrl+C
- [ ] **Step 5: Wire MCP server into Program.cs as a hosted service**
- [ ] **Step 6: Build and verify compilation**
- [ ] **Step 7: Commit**

### Task 3.2: MCP Tools

**Files:**
- Create: `src/CncBridge.Orchestrator/Mcp/Tools/ConvertProjectTool.cs`
- Create: `src/CncBridge.Orchestrator/Mcp/Tools/ValidateManifestTool.cs`
- Create: `src/CncBridge.Orchestrator/Mcp/Tools/GetStatusTool.cs`
- Create: `src/CncBridge.Orchestrator/Mcp/Tools/ListTemplatesTool.cs`
- Create: `src/CncBridge.Orchestrator/Mcp/Tools/GetTemplateMappingTool.cs`
- Create: `src/CncBridge.Tests/Mcp/ConvertProjectToolTests.cs`
- Create: `src/CncBridge.Tests/Mcp/McpServerIntegrationTests.cs`

- [ ] **Step 1: Write the failing test — ConvertProjectTool: Execute_WithValidManifest_ReturnsSuccess**
- [ ] **Step 2: Run test to verify it fails (RED)**
- [ ] **Step 3: Write ConvertProjectTool.cs:**
  - Input: manifestPath (string), options (optional ConvertOptions)
  - Validates manifest → runs automation → returns result with jobId, outputPath, duration
  - Reports progress via MCP notifications
- [ ] **Step 4: Write ValidateManifestTool.cs:**
  - Input: manifestPath (string)
  - Validates JSON Schema + template pre-flight check
  - Returns validation errors/warnings array
- [ ] **Step 5: Write GetStatusTool.cs:**
  - Returns: isRunning, queueDepth, lastJobTimestamp, carvecoProcessId
- [ ] **Step 6: Write ListTemplatesTool.cs:**
  - Input: filter (optional string)
  - Returns: array of { name, strategyCode, path, description }
- [ ] **Step 7: Write GetTemplateMappingTool.cs:**
  - Returns: full strategy→template mapping table
- [ ] **Step 8: Run test to verify it passes (GREEN)**
- [ ] **Step 9: Write McpServerIntegrationTests.cs for end-to-end MCP protocol flow**
- [ ] **Step 10: Commit**

### Task 3.3: MCP Resources & Prompts

**Files:**
- Create: `src/CncBridge.Orchestrator/Mcp/Resources/ManifestResource.cs`
- Create: `src/CncBridge.Orchestrator/Mcp/Resources/LogsResource.cs`
- Create: `src/CncBridge.Orchestrator/Mcp/Resources/TemplatesResource.cs`
- Create: `src/CncBridge.Orchestrator/Mcp/Prompts/AnalyzeManifestPrompt.cs`
- Create: `src/CncBridge.Orchestrator/Mcp/Prompts/DebugAutomationPrompt.cs`

- [ ] **Step 1: Write ManifestResource.cs — serves manifest://{jobId} with processed manifest JSON**
- [ ] **Step 2: Write LogsResource.cs — serves logs://{jobId} with automation log content**
- [ ] **Step 3: Write TemplatesResource.cs — serves templates:// with registered template list**
- [ ] **Step 4: Write AnalyzeManifestPrompt.cs — prompt template for AI analysis of manifest before conversion**
- [ ] **Step 5: Write DebugAutomationPrompt.cs — prompt template for guided debugging of failed runs**
- [ ] **Step 6: Register all resources and prompts in CncBridgeMcpServer**
- [ ] **Step 7: Commit**

### Task 3.4: Deployment Scripts

**Files:**
- Create: `scripts/install-service.ps1`
- Create: `scripts/uninstall-service.ps1`
- Create: `scripts/test-conversion.ps1`

- [ ] **Step 1: Write install-service.ps1:**
  - Register scheduled task (run at logon, user session)
  - Create data directories
  - Copy .tpt templates to data/templates/
  - Test Carveco executable path
- [ ] **Step 2: Write uninstall-service.ps1:**
  - Stop and remove scheduled task
  - Option to preserve or remove data directories
- [ ] **Step 3: Write test-conversion.ps1:**
  - Place a known-good manifest.json in inbox
  - Wait for processing (poll archive/ directory)
  - Verify output files exist
  - Report success/failure
- [ ] **Step 4: Commit**

### Task 3.5: Documentation

**Files:**
- Create: `docs/user-guide.md`
- Create: `docs/references/carveco-ui-map.md`

- [ ] **Step 1: Write user-guide.md:**
  - Installation instructions
  - Configuration guide (appsettings.json)
  - Lua gadget usage
  - MCP tool reference
  - Troubleshooting guide
- [ ] **Step 2: Write carveco-ui-map.md:**
  - Catalog all UI element AutomationId/Name selectors
  - Per Carveco version sections
  - Screenshot references
- [ ] **Step 3: Commit**

---

## Verification Checklist

- [ ] All unit tests pass (`dotnet test`)
- [ ] Manifest schema validates both full and minimal examples
- [ ] Lua gadget produces valid manifest.json from a test Vectric project
- [ ] MCP server starts and responds to `get_status` tool call
- [ ] `validate_manifest` tool correctly identifies missing templates
- [ ] `convert_project` tool completes end-to-end (with real Carveco instance)
- [ ] Failed conversions produce meaningful error logs in `failed/` directory
- [ ] Successful conversions produce output files and archive the manifest
- [ ] Deployment scripts install and uninstall cleanly
- [ ] User guide covers all common workflows and error scenarios
