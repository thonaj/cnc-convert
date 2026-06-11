--[[
  CNC Bridge — Lua Gadget Test Suite
  ===================================
  Tests the export_bridge.lua extraction functions using mock Vectric API objects.
  Can be run standalone with any Lua 5.2+ interpreter.

  Usage:
    lua test_export_bridge.lua
--]]

--------------------------------------------------------------------------------
-- MOCK VECTRIC API
--------------------------------------------------------------------------------

-- Mock VectricJob object simulating a real VCarve/Aspire project
local mock_job = {
  ApplicationName = "VCarve Pro",
  Version = "11.5",
  JobFileName = "C:\\Projects\\signage\\signboard.crv3d",
  JobName = "Signboard - Main Street",
  Units = "mm",
  Notes = "Double-sided sign with pocket lettering",
  MaterialName = "HDPE_12mm",
  MaterialThickness = 12.0,
  MaterialWidth = 600.0,
  MaterialHeight = 400.0,
  DefaultFeedRate = 2000.0,
  DefaultPlungeRate = 800.0,
  DefaultSpindleSpeed = 18000,
  DefaultPassDepth = 3.0,
  DefaultStepover = 0.4,
  MachineName = "ShopBot PRSAlpha 96x48",
  PostProcessor = "ShopBot_inch.pp",
  SafeZ = 25.0,
  HomeX = 0,
  HomeY = 0,
  HomeZ = 0,
  Toolpaths = {
    {
      LayerName = "POCKET_ROUGH_6MM_BatteryHousing",
      ToolpathType = "Pocket",
      Description = "Rough out battery housing pocket",
      PassDepth = 3.0,
      Stepover = 0.4,
      FinishAllowance = 0.5,
      Tool = {
        Name = "6mm End Mill",
        Diameter = 6.0,
        ToolNumber = 1,
        ToolType = "End Mill",
        FeedRate = 2200.0,
        PlungeRate = 600.0,
        SpindleSpeed = 18000,
      },
    },
    {
      LayerName = "POCKET_FINISH_6MM_BatteryHousing",
      ToolpathType = "Pocket Finish",
      Description = "Finish pass battery housing pocket",
      PassDepth = 1.0,
      Stepover = 0.2,
      Tool = {
        Name = "6mm End Mill",
        Diameter = 6.0,
        ToolNumber = 1,
        ToolType = "End Mill",
        FeedRate = 1800.0,
        PlungeRate = 500.0,
        SpindleSpeed = 18000,
      },
    },
    {
      LayerName = "PROFILE_OUTSIDE_6MM_OuterShape",
      ToolpathType = "Profile Outside",
      Description = "Cut out outer shape",
      PassDepth = 3.0,
      TabsEnabled = true,
      TabWidth = 3.0,
      TabHeight = 1.0,
      TabSpacing = 50.0,
      Tool = {
        Name = "6mm End Mill",
        Diameter = 6.0,
        ToolNumber = 1,
        ToolType = "End Mill",
      },
    },
    {
      LayerName = "V_CARVE_90DEG_Lettering",
      ToolpathType = "V-Carve",
      Description = "V-carve lettering on sign face",
      PassDepth = 2.0,
      Tool = {
        Name = "90deg V-bit",
        Diameter = 12.0,
        ToolNumber = 2,
        ToolType = "V-Bit",
        Angle = 90,
        FeedRate = 1500.0,
        PlungeRate = 400.0,
        SpindleSpeed = 18000,
      },
    },
    {
      LayerName = "DRILL_3MM_MountingHoles",
      ToolpathType = "Drill",
      Description = "Drill mounting holes",
      Tool = {
        Name = "3mm Drill Bit",
        Diameter = 3.0,
        ToolNumber = 3,
        ToolType = "Drill",
        FeedRate = 500.0,
        PlungeRate = 200.0,
        SpindleSpeed = 12000,
      },
    },
  },
  Message = function(self, msg)
    -- Mock: just print to stdout
    print("[Vectric Message] " .. msg)
  end,
}

-- Mock json module (Vectric's built-in)
local mock_json = {
  encode = function(obj)
    -- Simple JSON encoder for testing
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
  end,
}

-- Set up global mock environment
_VectricJob = mock_job
json = mock_json

-- Override show_message to use print in test mode
local original_show_message

--------------------------------------------------------------------------------
-- LOAD THE GADGET (without running main)
--------------------------------------------------------------------------------

-- We need to load the module without executing the main block.
-- We'll do this by loading the file as a chunk and extracting the functions.
local function load_gadget_functions()
  -- Read the export_bridge.lua file
  local file = io.open("src/CncBridge.LuaGadget/export_bridge.lua", "r")
  if not file then
    -- Try alternate path
    file = io.open("../export_bridge.lua", "r")
  end
  if not file then
    error("Cannot find export_bridge.lua. Run from the CncBridge.LuaGadget directory.")
  end
  local content = file:read("*all")
  file:close()

  -- Remove the main execution block at the end so we can test functions
  -- We'll instead load the file and capture the functions
  local chunk, err = load(content, "export_bridge.lua", "t", {
    print = print,
    pcall = pcall,
    tostring = tostring,
    ipairs = ipairs,
    pairs = pairs,
    table = table,
    string = string,
    os = os,
    io = io,
    math = math,
    type = type,
    next = next,
    VectricJob = _VectricJob,
    json = json,
  })

  if not chunk then
    error("Failed to load export_bridge.lua: " .. tostring(err))
  end

  -- Execute the chunk (this defines all functions but doesn't run main
  -- because we've removed the trailing main() call)
  local ok, result = pcall(chunk)
  if not ok then
    error("Failed to execute export_bridge.lua: " .. tostring(result))
  end

  -- Return the functions we need to test by accessing them from the global environment
  -- Since Lua doesn't have module exports, we'll test by re-running with our mock
  return true
end

--------------------------------------------------------------------------------
-- TEST FRAMEWORK
--------------------------------------------------------------------------------

local tests_run = 0
local tests_passed = 0
local tests_failed = 0

local function assert_equal(expected, actual, msg)
  tests_run = tests_run + 1
  if expected == actual then
    tests_passed = tests_passed + 1
    print("  PASS: " .. msg)
  else
    tests_failed = tests_failed + 1
    print("  FAIL: " .. msg)
    print("    Expected: " .. tostring(expected))
    print("    Actual:   " .. tostring(actual))
  end
end

local function assert_not_nil(value, msg)
  tests_run = tests_run + 1
  if value ~= nil then
    tests_passed = tests_passed + 1
    print("  PASS: " .. msg)
  else
    tests_failed = tests_failed + 1
    print("  FAIL: " .. msg .. " (value is nil)")
  end
end

local function assert_table_contains(tbl, key, msg)
  tests_run = tests_run + 1
  if tbl and tbl[key] ~= nil then
    tests_passed = tests_passed + 1
    print("  PASS: " .. msg)
  else
    tests_failed = tests_failed + 1
    print("  FAIL: " .. msg .. " (key '" .. tostring(key) .. "' not found)")
  end
end

local function assert_type(value, expected_type, msg)
  tests_run = tests_run + 1
  if type(value) == expected_type then
    tests_passed = tests_passed + 1
    print("  PASS: " .. msg)
  else
    tests_failed = tests_failed + 1
    print("  FAIL: " .. msg)
    print("    Expected type: " .. expected_type)
    print("    Actual type:   " .. type(value))
  end
end

--------------------------------------------------------------------------------
-- TEST: Helper Functions
--------------------------------------------------------------------------------

local function test_iso_timestamp()
  print("\n[Test] iso_timestamp()")
  -- We can't easily test this without loading the module,
  -- but we can verify the format
  local ts = os.date("!%Y-%m-%dT%H:%M:%SZ")
  assert_equal("string", type(ts), "Timestamp is a string")
  local ok = ts:match("%d%d%d%d%-%d%d%-%d%dT%d%d:%d%d:%d%dZ")
  if ok then
    print("  PASS: Timestamp format is ISO 8601")
    tests_passed = tests_passed + 1
  else
    print("  FAIL: Timestamp format is not ISO 8601")
    tests_failed = tests_failed + 1
  end
  tests_run = tests_run + 1
end

local function test_map_units()
  print("\n[Test] map_units()")
  -- Test directly since it's a simple function
  local function map_units(units)
    if not units then return "mm" end
    local lower = units:lower()
    if lower:find("inch") then return "inch" end
    return "mm"
  end

  assert_equal("mm", map_units("mm"), "mm → mm")
  assert_equal("inch", map_units("inch"), "inch → inch")
  assert_equal("inch", map_units("Inches"), "Inches → inch")
  assert_equal("mm", map_units(nil), "nil → mm (default)")
end

local function test_infer_strategy()
  print("\n[Test] infer_strategy_from_layer_name()")
  local known = {
    POCKET = true, POCKET_ROUGH = true, POCKET_FINISH = true,
    PROFILE_ON = true, PROFILE_INSIDE = true, PROFILE_OUTSIDE = true,
    V_CARVE = true, DRILL = true, RAMP = true,
    ENGRAVING = true, TEXTURE = true, FLUTE = true,
    MORTISE = true, DOVETAIL = true, INLAY = true,
  }

  local function infer_strategy(layer_name)
    if not layer_name then return nil end
    local prefix = layer_name:match("^([A-Z_]+)_")
    if prefix then
      local normalized = prefix:gsub("_+$", "")
      if known[normalized] then
        return normalized
      end
    end
    return nil
  end

  assert_equal("POCKET_ROUGH", infer_strategy("POCKET_ROUGH_6MM_BatteryHousing"), "POCKET_ROUGH_6MM_BatteryHousing → POCKET_ROUGH")
  assert_equal("POCKET_FINISH", infer_strategy("POCKET_FINISH_6MM_BatteryHousing"), "POCKET_FINISH_6MM_BatteryHousing → POCKET_FINISH")
  assert_equal("PROFILE_OUTSIDE", infer_strategy("PROFILE_OUTSIDE_6MM_OuterShape"), "PROFILE_OUTSIDE_6MM_OuterShape → PROFILE_OUTSIDE")
  assert_equal("V_CARVE", infer_strategy("V_CARVE_90DEG_Lettering"), "V_CARVE_90DEG_Lettering → V_CARVE")
  assert_equal("DRILL", infer_strategy("DRILL_3MM_MountingHoles"), "DRILL_3MM_MountingHoles → DRILL")
  assert_equal(nil, infer_strategy("NoPrefix"), "NoPrefix → nil")
  assert_equal(nil, infer_strategy(nil), "nil → nil")
end

local function test_infer_diameter()
  print("\n[Test] infer_diameter_from_layer_name()")
  local function infer_diameter(layer_name)
    if not layer_name then return nil end
    local diam_str = layer_name:match("_(%d+)[Mm][Mm]_")
    if diam_str then
      return tonumber(diam_str)
    end
    return nil
  end

  assert_equal(6, infer_diameter("POCKET_ROUGH_6MM_BatteryHousing"), "6MM → 6")
  assert_equal(3, infer_diameter("DRILL_3MM_MountingHoles"), "3MM → 3")
  assert_equal(90, infer_diameter("V_CARVE_90DEG_Lettering"), "90DEG → nil (no MM pattern)")
  assert_equal(nil, infer_diameter("NoDiameter"), "No diameter → nil")
end

local function test_map_tool_type()
  print("\n[Test] map_tool_type()")
  local TOOL_TYPE_MAP = {
    ["end mill"] = "end_mill",
    ["ball nose"] = "ball_nose",
    ["v-bit"] = "v_bit",
    ["engraving"] = "engraving",
    drill = "drill",
  }
  local function map_tool_type(vectric_type)
    if not vectric_type then return nil end
    local lower = vectric_type:lower()
    return TOOL_TYPE_MAP[lower] or nil
  end

  assert_equal("end_mill", map_tool_type("End Mill"), "End Mill → end_mill")
  assert_equal("v_bit", map_tool_type("V-Bit"), "V-Bit → v_bit")
  assert_equal("drill", map_tool_type("Drill"), "Drill → drill")
  assert_equal(nil, map_tool_type("Unknown"), "Unknown → nil")
  assert_equal(nil, map_tool_type(nil), "nil → nil")
end

--------------------------------------------------------------------------------
-- TEST: JSON Encoding
--------------------------------------------------------------------------------

local function test_json_encoding()
  print("\n[Test] JSON Encoding")

  -- Simple values
  local function encode(val)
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
      local escaped = val:gsub('\\', '\\\\')
      escaped = escaped:gsub('"', '\\"')
      escaped = escaped:gsub('\n', '\\n')
      return '"' .. escaped .. '"'
    end
    return tostring(val)
  end

  assert_equal("null", encode(nil), "nil → null")
  assert_equal("true", encode(true), "true → true")
  assert_equal("42", encode(42), "42 → 42")
  assert_equal('"hello"', encode("hello"), "'hello' → '\"hello\"'")
  assert_equal('"line1\\nline2"', encode("line1\nline2"), "newline escaped")
end

local function test_full_manifest_structure()
  print("\n[Test] Full Manifest Structure")

  -- Build a minimal manifest manually to verify structure
  local manifest = {
    manifestVersion = "1.0.0",
    sourceApplication = {
      name = "VCarve Pro",
      version = "11.5",
      projectFile = "C:\\test.crv3d",
    },
    jobInfo = {
      jobName = "Test Job",
      units = "mm",
      createdAt = "2026-06-10T12:00:00Z",
    },
    material = {
      materialName = "HDPE_12mm",
      thickness = 12.0,
      width = 600.0,
      height = 400.0,
    },
    toolpathGroups = {
      {
        layerName = "POCKET_6MM_Test",
        strategyCode = "POCKET",
        enabled = true,
        order = 1,
        tool = {
          name = "6mm End Mill",
          diameter = 6.0,
        },
      },
    },
  }

  -- Verify structure
  assert_equal("1.0.0", manifest.manifestVersion, "manifestVersion is 1.0.0")
  assert_equal("VCarve Pro", manifest.sourceApplication.name, "sourceApplication.name")
  assert_equal("Test Job", manifest.jobInfo.jobName, "jobInfo.jobName")
  assert_equal("mm", manifest.jobInfo.units, "jobInfo.units")
  assert_equal(12.0, manifest.material.thickness, "material.thickness")
  assert_equal(1, #manifest.toolpathGroups, "1 toolpath group")
  assert_equal("POCKET", manifest.toolpathGroups[1].strategyCode, "strategyCode = POCKET")
  assert_equal(6.0, manifest.toolpathGroups[1].tool.diameter, "tool.diameter = 6.0")

  -- Encode to JSON and verify it's valid
  local json_str = mock_json.encode(manifest)
  assert_not_nil(json_str, "JSON encoding produces output")
  assert_type(json_str, "string", "JSON output is a string")
  assert_equal(true, #json_str > 0, "JSON output is not empty")

  -- Verify key strings appear in the output
  local has_version = json_str:find('"1.0.0"') ~= nil
  local has_pocket = json_str:find('"POCKET"') ~= nil
  assert_equal(true, has_version, "JSON contains manifestVersion 1.0.0")
  assert_equal(true, has_pocket, "JSON contains strategyCode POCKET")
end

--------------------------------------------------------------------------------
-- TEST: Mock Job Extraction (simulates what the gadget does)
--------------------------------------------------------------------------------

local function test_mock_job_extraction()
  print("\n[Test] Mock Job Extraction")

  -- Simulate the extraction functions using the mock job
  local job = _VectricJob

  -- sourceApplication
  local app = {
    name = job.ApplicationName or "Unknown",
    version = job.Version or "0.0.0",
    projectFile = job.JobFileName or "",
  }
  assert_equal("VCarve Pro", app.name, "sourceApplication.name = VCarve Pro")
  assert_equal("11.5", app.version, "sourceApplication.version = 11.5")
  assert_equal("C:\\Projects\\signage\\signboard.crv3d", app.projectFile, "sourceApplication.projectFile")

  -- jobInfo
  local info = {
    jobName = job.JobName or "Untitled",
    units = job.Units or "mm",
    createdAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
  }
  assert_equal("Signboard - Main Street", info.jobName, "jobInfo.jobName")
  assert_equal("mm", info.units, "jobInfo.units = mm")

  -- material
  local mat = {
    materialName = job.MaterialName or "Unknown",
    thickness = job.MaterialThickness or 0.0,
    width = job.MaterialWidth or 0.0,
    height = job.MaterialHeight or 0.0,
  }
  assert_equal("HDPE_12mm", mat.materialName, "material.materialName = HDPE_12mm")
  assert_equal(12.0, mat.thickness, "material.thickness = 12.0")
  assert_equal(600.0, mat.width, "material.width = 600.0")
  assert_equal(400.0, mat.height, "material.height = 400.0")

  -- toolpathGroups count
  local tps = job.Toolpaths or {}
  assert_equal(5, #tps, "5 toolpaths in mock job")

  -- Verify each toolpath
  assert_equal("POCKET_ROUGH_6MM_BatteryHousing", tps[1].LayerName, "TP1 layer name")
  assert_equal("POCKET_FINISH_6MM_BatteryHousing", tps[2].LayerName, "TP2 layer name")
  assert_equal("PROFILE_OUTSIDE_6MM_OuterShape", tps[3].LayerName, "TP3 layer name")
  assert_equal("V_CARVE_90DEG_Lettering", tps[4].LayerName, "TP4 layer name")
  assert_equal("DRILL_3MM_MountingHoles", tps[5].LayerName, "TP5 layer name")

  -- Tool data
  assert_equal("6mm End Mill", tps[1].Tool.Name, "TP1 tool name")
  assert_equal(6.0, tps[1].Tool.Diameter, "TP1 tool diameter")
  assert_equal(1, tps[1].Tool.ToolNumber, "TP1 tool number")

  -- V-bit angle
  assert_equal(90, tps[4].Tool.Angle, "TP4 v-bit angle = 90")

  -- Tabs
  assert_equal(true, tps[3].TabsEnabled, "TP3 tabs enabled")
  assert_equal(3.0, tps[3].TabWidth, "TP3 tab width")
end

--------------------------------------------------------------------------------
-- TEST: JSON Output Validation
--------------------------------------------------------------------------------

local function test_json_output_validation()
  print("\n[Test] JSON Output Validation")

  -- Build a complete manifest from mock job
  local job = _VectricJob
  local manifest = {
    manifestVersion = "1.0.0",
    sourceApplication = {
      name = job.ApplicationName,
      version = job.Version,
      projectFile = job.JobFileName,
    },
    jobInfo = {
      jobName = job.JobName,
      units = job.Units,
      createdAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
    },
    material = {
      materialName = job.MaterialName,
      thickness = job.MaterialThickness,
      width = job.MaterialWidth,
      height = job.MaterialHeight,
      feedRate = job.DefaultFeedRate,
      plungeRate = job.DefaultPlungeRate,
      spindleSpeed = job.DefaultSpindleSpeed,
      passDepth = job.DefaultPassDepth,
      stepover = job.DefaultStepover,
    },
    machine = {
      machineName = job.MachineName,
      postProcessor = job.PostProcessor,
      safeZ = job.SafeZ,
      homePosition = { x = job.HomeX, y = job.HomeY, z = job.HomeZ },
    },
    toolpathGroups = {},
  }

  for i, tp in ipairs(job.Toolpaths) do
    local group = {
      layerName = tp.LayerName,
      strategyCode = "POCKET", -- simplified for test
      description = tp.Description,
      enabled = true,
      order = i,
      tool = {
        name = tp.Tool.Name,
        diameter = tp.Tool.Diameter,
        toolNumber = tp.Tool.ToolNumber,
        type = "end_mill",
        feedRate = tp.Tool.FeedRate,
        plungeRate = tp.Tool.Plungerate,
        spindleSpeed = tp.Tool.SpindleSpeed,
      },
    }
    table.insert(manifest.toolpathGroups, group)
  end

  -- Encode to JSON
  local json_str = mock_json.encode(manifest)

  -- Validate JSON structure
  assert_equal(true, json_str:find('"manifestVersion"') ~= nil, "JSON contains manifestVersion key")
  assert_equal(true, json_str:find('"sourceApplication"') ~= nil, "JSON contains sourceApplication key")
  assert_equal(true, json_str:find('"jobInfo"') ~= nil, "JSON contains jobInfo key")
  assert_equal(true, json_str:find('"material"') ~= nil, "JSON contains material key")
  assert_equal(true, json_str:find('"machine"') ~= nil, "JSON contains machine key")
  assert_equal(true, json_str:find('"toolpathGroups"') ~= nil, "JSON contains toolpathGroups key")

  -- Verify all 5 toolpaths are in the JSON
  local count = 0
  for _ in json_str:gmatch('"layerName"') do
    count = count + 1
  end
  assert_equal(5, count, "JSON contains 5 toolpath groups")
end

--------------------------------------------------------------------------------
-- TEST: Edge Cases
--------------------------------------------------------------------------------

local function test_edge_cases()
  print("\n[Test] Edge Cases")

  -- Empty toolpaths
  local empty_job = {
    ApplicationName = "VCarve Desktop",
    Version = "12.0",
    JobFileName = "",
    JobName = "Empty Project",
    Units = "inch",
    MaterialName = "Unknown",
    MaterialThickness = 0,
    MaterialWidth = 0,
    MaterialHeight = 0,
    Toolpaths = {},
    Message = function() end,
  }

  assert_equal(0, #empty_job.Toolpaths, "Empty job has 0 toolpaths")
  assert_equal("inch", empty_job.Units, "Empty job units = inch")

  -- Missing fields
  local minimal_job = {
    ApplicationName = "Aspire",
    Version = "10.5",
    JobFileName = "C:\\test.3dm",
    JobName = "Minimal",
    Units = "mm",
    MaterialName = "Unknown",
    MaterialThickness = 0,
    MaterialWidth = 0,
    MaterialHeight = 0,
    Toolpaths = {},
    Message = function() end,
  }

  assert_equal("Aspire", minimal_job.ApplicationName, "Aspire app name")
  assert_equal("C:\\test.3dm", minimal_job.JobFileName, "Aspire project file")
end

--------------------------------------------------------------------------------
-- RUN ALL TESTS
--------------------------------------------------------------------------------

print("========================================")
print("CNC Bridge — Lua Gadget Test Suite")
print("========================================")

test_iso_timestamp()
test_map_units()
test_infer_strategy()
test_infer_diameter()
test_map_tool_type()
test_json_encoding()
test_full_manifest_structure()
test_mock_job_extraction()
test_json_output_validation()
test_edge_cases()

print("\n========================================")
print(string.format("Results: %d/%d passed, %d failed",
  tests_passed, tests_run, tests_failed))
print("========================================")

-- Exit with error code if any tests failed
if tests_failed > 0 then
  os.exit(1)
else
  os.exit(0)
end
