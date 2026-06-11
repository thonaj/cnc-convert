--[[
  CNC Bridge — Vectric Export Gadget
  ===================================
  Extracts layer names, toolpath strategies, tool data, material settings,
  and machine configuration from the current Vectric (VCarve/Aspire) project
  and writes a standardized manifest.json to the configured inbox directory.

  Installation:
    1. Copy this file to your Vectric Gadgets folder:
       C:\Users\<USER>\Documents\Vectric Files\Gadgets\
    2. Configure INBOX_PATH below
    3. In VCarve/Aspire: Gadgets → CNC Bridge Export

  Layer Naming Convention:
    <STRATEGY>_<PASS>_<DIAM>_<Description>
    Example: POCKET_ROUGH_6MM_BatteryHousing

  Supported Strategy Codes:
    POCKET, POCKET_ROUGH, POCKET_FINISH,
    PROFILE_ON, PROFILE_INSIDE, PROFILE_OUTSIDE,
    V_CARVE, DRILL, RAMP,
    ENGRAVING, TEXTURE, FLUTE,
    MORTISE, DOVETAIL, INLAY
--]]

--------------------------------------------------------------------------------
-- CONFIGURATION
-- Edit these values before first use
--------------------------------------------------------------------------------

local INBOX_PATH = "C:\\Git\\cnc-convert\\data\\inbox"
local MANIFEST_VERSION = "1.0.0"

--------------------------------------------------------------------------------
-- STRATEGY CODE LOOKUP
-- Maps Vectric toolpath types to canonical strategy codes.
-- Key = Vectric toolpath type string (lowercase), Value = strategy code
--------------------------------------------------------------------------------

local STRATEGY_MAP = {
  pocket = "POCKET",
  ["pocket rough"] = "POCKET_ROUGH",
  ["pocket finish"] = "POCKET_FINISH",
  profile = "PROFILE_ON",
  ["profile on"] = "PROFILE_ON",
  ["profile inside"] = "PROFILE_INSIDE",
  ["profile outside"] = "PROFILE_OUTSIDE",
  vcarve = "V_CARVE",
  ["v-carve"] = "V_CARVE",
  drill = "DRILL",
  ramp = "RAMP",
  ["ramp entry"] = "RAMP",
  engraving = "ENGRAVING",
  texture = "TEXTURE",
  flute = "FLUTE",
  mortise = "MORTISE",
  dovetail = "DOVETAIL",
  inlay = "INLAY",
}

-- Tool geometry type mapping
local TOOL_TYPE_MAP = {
  ["end mill"] = "end_mill",
  ["ball nose"] = "ball_nose",
  ["v-bit"] = "v_bit",
  ["engraving"] = "engraving",
  drill = "drill",
}

-- Application name mapping
local APP_NAME_MAP = {
  ["VCarve Pro"] = "VCarve Pro",
  ["VCarve Desktop"] = "VCarve Desktop",
  Aspire = "Aspire",
}

--------------------------------------------------------------------------------
-- HELPER FUNCTIONS
--------------------------------------------------------------------------------

--- Format a timestamp as ISO 8601.
local function iso_timestamp()
  return os.date("!%Y-%m-%dT%H:%M:%SZ")
end

--- Safely read a value, returning nil if the object or field doesn't exist.
local function safe_read(obj, ...)
  if obj == nil then return nil end
  local current = obj
  for _, field in ipairs({...}) do
    if type(current) ~= "table" then return nil end
    current = current[field]
    if current == nil then return nil end
  end
  return current
end

--- Infer strategy code from a layer name following the convention:
---   <STRATEGY>_<PASS>_<DIAM>_<Description>
--- Falls back to nil if no match.
local function infer_strategy_from_layer_name(layer_name)
  if not layer_name then return nil end
  local prefix = layer_name:match("^([A-Z_]+)_")
  if prefix then
    -- Normalize: strip trailing underscore, check against known codes
    local normalized = prefix:gsub("_+$", "")
    local known = {
      POCKET = true, POCKET_ROUGH = true, POCKET_FINISH = true,
      PROFILE_ON = true, PROFILE_INSIDE = true, PROFILE_OUTSIDE = true,
      V_CARVE = true, DRILL = true, RAMP = true,
      ENGRAVING = true, TEXTURE = true, FLUTE = true,
      MORTISE = true, DOVETAIL = true, INLAY = true,
    }
    if known[normalized] then
      return normalized
    end
  end
  return nil
end

--- Infer tool diameter from layer name (e.g., "6MM" → 6.0)
local function infer_diameter_from_layer_name(layer_name)
  if not layer_name then return nil end
  local diam_str = layer_name:match("_(%d+)[Mm][Mm]_")
  if diam_str then
    return tonumber(diam_str)
  end
  return nil
end

--- Map a Vectric tool type string to the canonical tool type enum.
local function map_tool_type(vectric_type)
  if not vectric_type then return nil end
  local lower = vectric_type:lower()
  return TOOL_TYPE_MAP[lower] or nil
end

--- Map a Vectric application name to the schema enum.
local function map_app_name(name)
  if not name then return nil end
  return APP_NAME_MAP[name] or name
end

--- Map Vectric units string to "mm" or "inch".
local function map_units(units)
  if not units then return "mm" end
  local lower = units:lower()
  if lower:find("inch") then return "inch" end
  return "mm"
end

--------------------------------------------------------------------------------
-- EXTRACTION FUNCTIONS
--------------------------------------------------------------------------------

--- Extract source application information.
--- @param job VectricJob object
--- @return table { name, version, projectFile }
local function extract_source_application(job)
  local app_name = map_app_name(safe_read(job, "ApplicationName"))
  local version = safe_read(job, "Version")
  local project_file = safe_read(job, "JobFileName")

  return {
    name = app_name or "Unknown",
    version = version or "0.0.0",
    projectFile = project_file or "",
  }
end

--- Extract job-level metadata.
--- @param job VectricJob object
--- @return table { jobName, units, createdAt, notes? }
local function extract_job_info(job)
  local job_name = safe_read(job, "JobName") or "Untitled"
  local units = map_units(safe_read(job, "Units"))
  local notes = safe_read(job, "Notes")

  local info = {
    jobName = job_name,
    units = units,
    createdAt = iso_timestamp(),
  }

  if notes and notes ~= "" then
    info.notes = notes
  end

  return info
end

--- Extract material and stock dimensions.
--- @param job VectricJob object
--- @return table { materialName, thickness, width, height, feedRate?, plungeRate?, spindleSpeed?, passDepth?, stepover? }
local function extract_material(job)
  local material = {}

  -- Try to read material name from job
  local mat_name = safe_read(job, "MaterialName")
  material.materialName = mat_name or "Unknown"

  -- Stock dimensions
  material.thickness = safe_read(job, "MaterialThickness") or 0.0
  material.width = safe_read(job, "MaterialWidth") or 0.0
  material.height = safe_read(job, "MaterialHeight") or 0.0

  -- Default feeds/speeds (can be overridden per toolpath)
  -- These may not be available in all Vectric API versions
  local feed = safe_read(job, "DefaultFeedRate")
  if feed then material.feedRate = feed end

  local plunge = safe_read(job, "DefaultPlungeRate")
  if plunge then material.plungeRate = plunge end

  local spindle = safe_read(job, "DefaultSpindleSpeed")
  if spindle then material.spindleSpeed = spindle end

  local pass_depth = safe_read(job, "DefaultPassDepth")
  if pass_depth then material.passDepth = pass_depth end

  local stepover = safe_read(job, "DefaultStepover")
  if stepover then material.stepover = stepover end

  return material
end

--- Extract machine configuration.
--- @param job VectricJob object
--- @return table { machineName?, postProcessor?, safeZ?, homePosition? }
local function extract_machine(job)
  local machine = {}

  local machine_name = safe_read(job, "MachineName")
  if machine_name then machine.machineName = machine_name end

  local post = safe_read(job, "PostProcessor")
  if post then machine.postProcessor = post end

  local safe_z = safe_read(job, "SafeZ")
  if safe_z then machine.safeZ = safe_z end

  local home_x = safe_read(job, "HomeX")
  local home_y = safe_read(job, "HomeY")
  local home_z = safe_read(job, "HomeZ")
  if home_x ~= nil and home_y ~= nil and home_z ~= nil then
    machine.homePosition = { x = home_x, y = home_y, z = home_z }
  end

  -- Only return if we have at least one field
  if next(machine) == nil then return nil end
  return machine
end

--- Extract tool information from a Vectric toolpath object.
--- @param tp Vectric toolpath object
--- @return table { name, diameter, toolNumber?, type?, angle?, feedRate?, plungeRate?, spindleSpeed? }
local function extract_tool(tp)
  local tool = safe_read(tp, "Tool")
  if not tool then
    return { name = "Unknown", diameter = 0.0 }
  end

  local result = {
    name = safe_read(tool, "Name") or "Unknown",
    diameter = safe_read(tool, "Diameter") or 0.0,
  }

  local tool_num = safe_read(tool, "ToolNumber")
  if tool_num then result.toolNumber = tool_num end

  local tool_type = safe_read(tool, "ToolType")
  local mapped_type = map_tool_type(tool_type)
  if mapped_type then result.type = mapped_type end

  -- V-bit angle
  local angle = safe_read(tool, "Angle")
  if angle then result.angle = angle end

  -- Feeds/speeds from tool (may differ from material defaults)
  local feed = safe_read(tool, "FeedRate")
  if feed then result.feedRate = feed end

  local plunge = safe_read(tool, "PlungeRate")
  if plunge then result.plungeRate = plunge end

  local spindle = safe_read(tool, "SpindleSpeed")
  if spindle then result.spindleSpeed = spindle end

  return result
end

--- Extract strategy-specific parameters from a toolpath.
--- @param tp Vectric toolpath object
--- @return table { passDepth?, stepover?, finishAllowance?, tabs?, ... }
local function extract_parameters(tp)
  local params = {}

  local pass_depth = safe_read(tp, "PassDepth")
  if pass_depth then params.passDepth = pass_depth end

  local stepover = safe_read(tp, "Stepover")
  if stepover then params.stepover = stepover end

  local finish_allowance = safe_read(tp, "FinishAllowance")
  if finish_allowance then params.finishAllowance = finish_allowance end

  -- Tabs
  local tabs_enabled = safe_read(tp, "TabsEnabled")
  if tabs_enabled ~= nil then
    params.tabs = {
      enabled = tabs_enabled,
      width = safe_read(tp, "TabWidth"),
      height = safe_read(tp, "TabHeight"),
      spacing = safe_read(tp, "TabSpacing"),
    }
  end

  -- Lead-in
  local leadin_type = safe_read(tp, "LeadInType")
  if leadin_type then
    params.leadIn = {
      type = leadin_type,
      length = safe_read(tp, "LeadInLength"),
      angle = safe_read(tp, "LeadInAngle"),
    }
  end

  -- Lead-out
  local leadout_type = safe_read(tp, "LeadOutType")
  if leadout_type then
    params.leadOut = {
      type = leadout_type,
      length = safe_read(tp, "LeadOutLength"),
      angle = safe_read(tp, "LeadOutAngle"),
    }
  end

  -- Only return if we have at least one field
  if next(params) == nil then return nil end
  return params
end

--- Extract all toolpath groups from the job.
--- @param job VectricJob object
--- @return table Array of ToolpathGroup objects
local function extract_toolpath_groups(job)
  local groups = {}
  local toolpaths = safe_read(job, "Toolpaths")

  if not toolpaths or type(toolpaths) ~= "table" then
    return groups
  end

  for i, tp in ipairs(toolpaths) do
    local layer_name = safe_read(tp, "LayerName") or ("Toolpath_" .. i)
    local tp_type = safe_read(tp, "ToolpathType")

    -- Determine strategy code: try layer name first, then toolpath type
    local strategy = infer_strategy_from_layer_name(layer_name)
    if not strategy and tp_type then
      strategy = STRATEGY_MAP[tp_type:lower()]
    end
    -- Fallback
    if not strategy then
      strategy = "POCKET"
    end

    local group = {
      layerName = layer_name,
      strategyCode = strategy,
      description = safe_read(tp, "Description") or "",
      enabled = true,
      order = i,
      tool = extract_tool(tp),
    }

    -- Optional description
    local desc = safe_read(tp, "Description")
    if desc and desc ~= "" then
      group.description = desc
    end

    -- Parameters
    local params = extract_parameters(tp)
    if params then
      group.parameters = params
    end

    -- Infer diameter from layer name if tool didn't provide it
    if group.tool.diameter == 0.0 then
      local inferred_diam = infer_diameter_from_layer_name(layer_name)
      if inferred_diam then
        group.tool.diameter = inferred_diam
      end
    end

    table.insert(groups, group)
  end

  return groups
end

--- Build the complete manifest table from all extracted data.
--- @param job VectricJob object
--- @return table Complete manifest
local function build_manifest(job)
  local manifest = {
    manifestVersion = MANIFEST_VERSION,
    sourceApplication = extract_source_application(job),
    jobInfo = extract_job_info(job),
    material = extract_material(job),
    toolpathGroups = extract_toolpath_groups(job),
  }

  -- Optional machine section
  local machine = extract_machine(job)
  if machine then
    manifest.machine = machine
  end

  return manifest
end

--- Encode a Lua table to a JSON string.
--- This is a minimal JSON encoder for the manifest structure.
--- Falls back to Vectric's built-in json module if available.
--- @param obj any
--- @return string JSON string
local function to_json(obj)
  -- Try Vectric's built-in json module first
  local success, result = pcall(function()
    return json.encode(obj)
  end)
  if success then
    return result
  end

  -- Fallback: manual JSON encoding for simple structures
  local function encode(val, indent)
    indent = indent or 0
    local pad = string.rep("  ", indent)
    local inner_pad = string.rep("  ", indent + 1)

    if type(val) == "nil" then
      return "null"
    elseif type(val) == "boolean" then
      return tostring(val)
    elseif type(val) == "number" then
      if val == math.floor(val) then
        return tostring(val)
      else
        return string.format("%g", val)
      end
    elseif type(val) == "string" then
      -- Escape special characters
      local escaped = val:gsub('\\', '\\\\')
      escaped = escaped:gsub('"', '\\"')
      escaped = escaped:gsub('\n', '\\n')
      escaped = escaped:gsub('\r', '\\r')
      escaped = escaped:gsub('\t', '\\t')
      return '"' .. escaped .. '"'
    elseif type(val) == "table" then
      local is_array = true
      local count = 0
      for k, _ in pairs(val) do
        count = count + 1
        if type(k) ~= "number" or k ~= count then
          is_array = false
          break
        end
      end

      if is_array and count > 0 then
        local parts = {}
        for _, v in ipairs(val) do
          table.insert(parts, inner_pad .. encode(v, indent + 1))
        end
        return "[\n" .. table.concat(parts, ",\n") .. "\n" .. pad .. "]"
      elseif is_array and count == 0 then
        return "[]"
      else
        local parts = {}
        -- Sort keys for deterministic output
        local keys = {}
        for k, _ in pairs(val) do
          table.insert(keys, k)
        end
        table.sort(keys)
        for _, k in ipairs(keys) do
          local v = val[k]
          if v ~= nil then
            local key_str = encode(k, indent + 1)
            local val_str = encode(v, indent + 1)
            table.insert(parts, inner_pad .. key_str .. ": " .. val_str)
          end
        end
        if #parts == 0 then
          return "{}"
        end
        return "{\n" .. table.concat(parts, ",\n") .. "\n" .. pad .. "}"
      end
    else
      return tostring(val)
    end
  end

  return encode(obj, 0)
end

--- Write the manifest to the inbox directory.
--- @param manifest table The manifest to write
--- @return boolean success, string message
local function write_manifest(manifest)
  local json_str = to_json(manifest)
  if not json_str or json_str == "" then
    return false, "Failed to encode manifest to JSON"
  end

  -- Ensure inbox directory exists
  local mkdir_cmd = 'if not exist "' .. INBOX_PATH .. '" mkdir "' .. INBOX_PATH .. '"'
  os.execute(mkdir_cmd)

  -- Write the file
  local filepath = INBOX_PATH .. "\\manifest.json"
  local file, err = io.open(filepath, "w")
  if not file then
    return false, "Cannot write to " .. filepath .. ": " .. (err or "unknown error")
  end

  file:write(json_str)
  file:close()

  return true, "Manifest written to " .. filepath
end

--- Show a message in Vectric's message window.
--- @param msg string The message to display
local function show_message(msg)
  local success, result = pcall(function()
    VectricJob.Message(msg)
  end)
  if not success then
    -- Fallback: print to stdout
    print(msg)
  end
end

--------------------------------------------------------------------------------
-- MAIN ENTRY POINT
--------------------------------------------------------------------------------

local function main()
  show_message("CNC Bridge Export: Starting extraction...")

  -- Validate we have a job
  if not VectricJob then
    show_message("CNC Bridge Export: ERROR - No active Vectric job found.")
    return
  end

  -- Build the manifest
  local success, manifest = pcall(build_manifest, VectricJob)
  if not success then
    show_message("CNC Bridge Export: ERROR - Failed to extract project data: " .. tostring(manifest))
    return
  end

  -- Validate we have toolpaths
  if #manifest.toolpathGroups == 0 then
    show_message("CNC Bridge Export: WARNING - No toolpaths found in project. Manifest will be written with empty toolpath list.")
  end

  -- Write the manifest
  local ok, msg = write_manifest(manifest)
  if ok then
    show_message("CNC Bridge Export: SUCCESS - " .. msg)
    show_message(string.format("  Toolpaths exported: %d", #manifest.toolpathGroups))
    show_message(string.format("  Material: %s (%g x %g x %g %s)",
      manifest.material.materialName,
      manifest.material.width,
      manifest.material.height,
      manifest.material.thickness,
      manifest.jobInfo.units))
  else
    show_message("CNC Bridge Export: ERROR - " .. msg)
  end
end

-- Run the main function with error protection
local ok, err = pcall(main)
if not ok then
  show_message("CNC Bridge Export: UNEXPECTED ERROR - " .. tostring(err))
end
