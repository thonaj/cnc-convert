<#
.SYNOPSIS
    Deploys the CNC Bridge Lua gadget to Vectric's Gadgets directory.

.DESCRIPTION
    This script copies export_bridge.lua to the user's Vectric Gadgets folder
    and ensures the inbox directory exists. It detects Vectric installations
    from common locations and the registry.

.PARAMETER GadgetSourcePath
    Path to the export_bridge.lua file. Defaults to the script's sibling
    src/CncBridge.LuaGadget/ directory.

.PARAMETER InboxPath
    Path to the CNC Bridge inbox directory. Defaults to
    C:\Git\cnc-convert\data\inbox.

.PARAMETER VectricGadgetsPath
    Override the Vectric Gadgets folder path. If not provided, the script
    attempts to detect it automatically.

.EXAMPLE
    .\deploy-lua-gadget.ps1

.EXAMPLE
    .\deploy-lua-gadget.ps1 -GadgetSourcePath "D:\my-fork\src\CncBridge.LuaGadget\export_bridge.lua"
#>

param(
    [string]$GadgetSourcePath = "",
    [string]$InboxPath = "C:\Git\cnc-convert\data\inbox",
    [string]$VectricGadgetsPath = ""
)

#region Helper Functions

function Write-Step {
    param([string]$Message)
    Write-Host ">>> $Message" -ForegroundColor Cyan
}

function Write-Success {
    param([string]$Message)
    Write-Host "[OK] $Message" -ForegroundColor Green
}

function Write-Warning {
    param([string]$Message)
    Write-Host "[WARN] $Message" -ForegroundColor Yellow
}

function Write-Error {
    param([string]$Message)
    Write-Host "[ERROR] $Message" -ForegroundColor Red
}

function Test-CommandExists {
    param([string]$Command)
    return [bool](Get-Command $Command -ErrorAction SilentlyContinue)
}

#endregion

#region Path Detection

Write-Step "Detecting paths..."

# Determine script root (where this script lives)
$ScriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepoRoot = Resolve-Path (Join-Path $ScriptRoot "..")

# Gadget source path
if (-not $GadgetSourcePath) {
    $GadgetSourcePath = Join-Path $RepoRoot "src\CncBridge.LuaGadget\export_bridge.lua"
}

# Detect Vectric Gadgets folder
if (-not $VectricGadgetsPath) {
    $DocumentsPath = [Environment]::GetFolderPath("MyDocuments")
    $VectricGadgetsPath = Join-Path $DocumentsPath "Vectric Files\Gadgets"

    # Try alternate locations if not found
    if (-not (Test-Path $VectricGadgetsPath)) {
        $AlternatePaths = @(
            Join-Path $env:LOCALAPPDATA "Vectric\Gadgets",
            Join-Path $env:ProgramData "Vectric\Gadgets",
            "C:\Program Files\Vectric\Gadgets"
        )
        foreach ($alt in $AlternatePaths) {
            if (Test-Path $alt) {
                $VectricGadgetsPath = $alt
                break
            }
        }
    }
}

#endregion

#region Validation

Write-Step "Validating paths..."

# Check gadget source exists
if (-not (Test-Path $GadgetSourcePath)) {
    Write-Error "Gadget source not found at: $GadgetSourcePath"
    Write-Host ""
    Write-Host "Please specify the correct path using -GadgetSourcePath parameter."
    Write-Host "Example: .\deploy-lua-gadget.ps1 -GadgetSourcePath `"D:\path\to\export_bridge.lua`""
    exit 1
}
Write-Success "Gadget source found: $GadgetSourcePath"

# Check or create Vectric Gadgets folder
if (-not (Test-Path $VectricGadgetsPath)) {
    Write-Warning "Vectric Gadgets folder not found at: $VectricGadgetsPath"
    Write-Step "Creating Vectric Gadgets folder..."
    try {
        New-Item -ItemType Directory -Path $VectricGadgetsPath -Force | Out-Null
        Write-Success "Created: $VectricGadgetsPath"
    }
    catch {
        Write-Error "Failed to create Vectric Gadgets folder: $_"
        exit 1
    }
}
else {
    Write-Success "Vectric Gadgets folder found: $VectricGadgetsPath"
}

#endregion

#region Deployment

Write-Step "Deploying gadget..."

$DestinationPath = Join-Path $VectricGadgetsPath "export_bridge.lua"

try {
    Copy-Item -Path $GadgetSourcePath -Destination $DestinationPath -Force
    Write-Success "Copied to: $DestinationPath"
}
catch {
    Write-Error "Failed to copy gadget: $_"
    exit 1
}

#endregion

#region Inbox Directory

Write-Step "Ensuring inbox directory exists..."

try {
    if (-not (Test-Path $InboxPath)) {
        New-Item -ItemType Directory -Path $InboxPath -Force | Out-Null
        Write-Success "Created inbox: $InboxPath"
    }
    else {
        Write-Success "Inbox exists: $InboxPath"
    }
}
catch {
    Write-Error "Failed to create inbox directory: $_"
    exit 1
}

#endregion

#region Summary

Write-Host ""
Write-Host "========================================" -ForegroundColor Green
Write-Host "  Deployment Complete!" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Green
Write-Host ""
Write-Host "  Gadget installed: $DestinationPath" -ForegroundColor White
Write-Host "  Inbox directory:  $InboxPath" -ForegroundColor White
Write-Host ""
Write-Host "  Next steps:" -ForegroundColor Yellow
Write-Host "  1. Open VCarve/Aspire" -ForegroundColor Yellow
Write-Host "  2. Open a project" -ForegroundColor Yellow
Write-Host "  3. Go to Gadgets -> CNC Bridge Export" -ForegroundColor Yellow
Write-Host "  4. Check Message Window for results" -ForegroundColor Yellow
Write-Host ""

#endregion
