# CNC Bridge — Vectric Lua Gadget

A Lua script that runs inside **VCarve Pro**, **VCarve Desktop**, or **Aspire** to extract project data and write a standardized `manifest.json` for the CNC Bridge orchestrator.

## Installation

1. **Locate your Vectric Gadgets folder:**
   ```
   C:\Users\<YourUsername>\Documents\Vectric Files\Gadgets\
   ```

2. **Copy the script:**
   - Copy `export_bridge.lua` to the Gadgets folder above
   - The filename (without `.lua`) becomes the menu item name in Vectric

3. **Configure the inbox path:**
   - Open `export_bridge.lua` in a text editor
   - Find the `INBOX_PATH` variable at the top of the file (line ~40)
   - Set it to the absolute path of your CNC Bridge inbox directory:
     ```lua
     local INBOX_PATH = "C:\\Git\\cnc-convert\\data\\inbox"
     ```
   - Use double backslashes (`\\`) for Windows paths

## Usage

1. Open your project in VCarve/Aspire
2. Go to **Gadgets → CNC Bridge Export**
3. Check the **Message Window** (View → Message Window) for results:
   - **SUCCESS:** Manifest written to inbox
   - **WARNING:** No toolpaths found (manifest still written)
   - **ERROR:** See message for details

## What It Extracts

| Manifest Section | Source |
|-----------------|--------|
| `sourceApplication` | Vectric application name, version, project file path |
| `jobInfo` | Job name, units (mm/inch), creation timestamp |
| `material` | Stock dimensions, material name, default feeds/speeds |
| `machine` | Machine name, post-processor, safe Z, home position |
| `toolpathGroups` | Layer names, strategy codes, tool data, parameters |

## Layer Naming Convention

For best results, name your Vectric layers using this convention:

```
<STRATEGY>_<PASS>_<DIAM>_<Description>
```

**Examples:**
| Layer Name | Strategy | Pass | Tool Diameter |
|-----------|----------|------|---------------|
| `POCKET_ROUGH_6MM_BatteryHousing` | POCKET_ROUGH | Rough | 6mm |
| `POCKET_FINISH_6MM_BatteryHousing` | POCKET_FINISH | Finish | 6mm |
| `PROFILE_OUTSIDE_6MM_OuterShape` | PROFILE_OUTSIDE | — | 6mm |
| `V_CARVE_90DEG_Lettering` | V_CARVE | — | 90° V-bit |
| `DRILL_3MM_MountingHoles` | DRILL | — | 3mm |

### Supported Strategy Codes

| Code | Description |
|------|-------------|
| `POCKET` | Standard pocket machining |
| `POCKET_ROUGH` | Roughing pass for pockets |
| `POCKET_FINISH` | Finish pass for pockets |
| `PROFILE_ON` | Profile toolpath on the line |
| `PROFILE_INSIDE` | Profile toolpath inside the vector |
| `PROFILE_OUTSIDE` | Profile toolpath outside the vector |
| `V_CARVE` | V-carving with v-bit tool |
| `DRILL` | Drilling operation |
| `RAMP` | Ramping entry move |
| `ENGRAVING` | Engraving operation |
| `TEXTURE` | Texturing operation |
| `FLUTE` | Fluting operation |
| `MORTISE` | Mortise operation |
| `DOVETAIL` | Dovetail joinery |
| `INLAY` | Inlay operation |

## Output

The script writes a single file:

```
{INBOX_PATH}/manifest.json
```

This file conforms to the [CNC Bridge Manifest Schema](../../docs/schemas/manifest-schema.json).

## Troubleshooting

| Symptom | Likely Cause | Solution |
|---------|-------------|----------|
| "No active Vectric job found" | No project is open | Open a project first |
| "Cannot write to inbox" | INBOX_PATH doesn't exist or is not writable | Check path, create directory manually |
| "No toolpaths found" | Project has no toolpaths | Create at least one toolpath |
| Gadget doesn't appear in menu | Script not in correct folder | Check Gadgets folder path |
| Script error on run | Vectric API version mismatch | Check Vectric version, report issue |

## Testing

A test suite is provided in the `test/` directory:

```bash
# From the CncBridge.LuaGadget directory
lua test/test_export_bridge.lua
```

This runs standalone with mock Vectric API objects and does not require Vectric to be installed.

## Deployment

Use the PowerShell deployment script to automate installation:

```powershell
.\scripts\deploy-lua-gadget.ps1
```

This will:
1. Detect your Vectric installation and Gadgets folder
2. Copy `export_bridge.lua` to the Gadgets folder
3. Create the inbox directory if needed
