local https = require("ssl.https")
local ltn12 = require("ltn12")
local json = require("json")
local Settings = require("settings_manager")
local Provider = require("ai_provider")

local CONFIGURATION = nil
local success, result = pcall(function() return require("configuration") end)
if success then
  CONFIGURATION = result
end

-- Backwards compatibility for older local installs that still have api_key.lua.
local legacy_api_key = nil
success, result = pcall(function() return require("api_key") end)
if success and result then
  legacy_api_key = result.key
end

local function get_settings(runtime_settings)
  local settings = Settings.normalize(runtime_settings or (CONFIGURATION and CONFIGURATION.ai_settings) or {})
  settings = Settings.apply_configuration_defaults(settings, CONFIGURATION)
  if legacy_api_key and legacy_api_key ~= "" and settings.profiles.perplexity.api_key == "" then
    settings.profiles.perplexity.api_key = legacy_api_key
  end
  return settings
end

local function decode_response(response_text)
  local ok, decoded = pcall(function()
    return json.decode(response_text)
  end)
  if ok then
    return decoded
  end
  return nil
end

local function queryAI(message_history, runtime_settings)
  local settings = get_settings(runtime_settings)
  local profile = Settings.get_active_profile(settings)

  if not profile.api_key or profile.api_key == "" then
    return "AI Dictionary API key is not configured. Open AI Dictionary settings and enter an API key."
  end

  local provider_request = Provider.build_request(message_history, profile)
  local requestBody = json.encode(provider_request.body)
  provider_request.headers["Content-Length"] = tostring(#requestBody)

  local responseBody = {}

  https.TIMEOUT = tonumber(profile.timeout) or 30

  local _, code = https.request {
    url = provider_request.url,
    method = provider_request.method,
    headers = provider_request.headers,
    source = ltn12.source.string(requestBody),
    sink = ltn12.sink.table(responseBody),
  }

  local code_number = tonumber(code)
  local response_text = table.concat(responseBody)

  if not code_number or code_number < 200 or code_number >= 300 then
    return "Error querying AI provider: " .. tostring(code) .. "\n\nResponse: " .. response_text
  end

  local response = decode_response(response_text)
  if not response then
    return "Error parsing AI provider response."
  end

  local answer = Provider.extract_text(response, profile)
  if answer and answer ~= "" then
    return answer
  end

  return "AI provider response did not include text content."
end

return queryAI
