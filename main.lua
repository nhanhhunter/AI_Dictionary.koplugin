local Device = require("device")
local ButtonDialog = require("ui/widget/buttondialog")
local DataStorage = require("datastorage")
local InputContainer = require("ui/widget/container/inputcontainer")
local InfoMessage = require("ui/widget/infomessage")
local LuaSettings = require("luasettings")
local MultiConfirmBox = require("ui/widget/multiconfirmbox")
local MultiInputDialog = require("ui/widget/multiinputdialog")
local NetworkMgr = require("ui/network/manager")
local T = require("ffi/util").template
local _ = require("gettext")

local UIManager = require("ui/uimanager")
local ChatGPTViewer = require("chatgptviewer")

local queryAI = require("gpt_query")
local ModelLoader = require("model_loader")
local Settings = require("settings_manager")

local clean_up_string = require("string_cleanup")

local get_selection_in_context = require("selection_context")

local save_lookup_entry = require("lookups_log")

local CONFIGURATION = {}
local config_ok, config_result = pcall(function() return require("configuration") end)
if config_ok and config_result then
  CONFIGURATION = config_result
end

local MAX_HL = 2000
local MAX_TITLE = 100

local AskGPT = InputContainer:new {
  name = "askgpt",
  is_doc_only = true,
  settings_file = DataStorage:getSettingsDir() .. "/aidictionary.lua",
  ai_settings = nil,
  ai_lua_settings = nil,
  updated = nil,
}

local function capitalize_first(s)
    return (s:gsub("^%l", string.upper))
end

function AskGPT:Query(_reader_highlight_instance, dialog_title, preface_with_selection, query)
  local ui = self.ui
  local title, author =
    ui.document:getProps().title or "Unknown Title",
    ui.document:getProps().authors
  if type(author) == "table" then
    author = table.concat(author, ", ")
  end
  author = (author and author ~= "" and author) or "Unknown Author"

  local highlightedText = tostring(_reader_highlight_instance.selected_text.text) or "Nothing highlighted"
  local safeTitle = clean_up_string(title, MAX_TITLE)
  local safeAuthor = clean_up_string(author, MAX_TITLE)
  local safeHighlightedText = clean_up_string(highlightedText, MAX_HL)

  local selectionInContext = get_selection_in_context(self.ui.document, highlightedText)
  local safeSelectionInContext = clean_up_string(selectionInContext, MAX_HL)

  local titleCaseSelection = capitalize_first(safeHighlightedText)

  local waitMessage = "Getting the answer..."

  local online = NetworkMgr:isOnline()

  if not online then
    waitMessage = "You are offline. AI lookup requires an active internet connection."
  end

  local chatgpt_viewer = ChatGPTViewer:new {
    title = dialog_title,
    text = string.format(waitMessage),
    onAskQuestion = nil
  }

  ui.highlight:onClose()
  UIManager:show(chatgpt_viewer)

  local file_path = self.ui.document.file

  if not string.find(file_path, "- AI Lookups") then
    save_lookup_entry(file_path, safeTitle, dialog_title, safeSelectionInContext)
  end

  if not online then
    return
  end

  UIManager:scheduleIn(0.01, function()
    local message_history = {
    {
      role = "user",
      content = string.format(query, safeTitle, safeAuthor, safeHighlightedText, safeSelectionInContext)
    }}

    local answer = queryAI(message_history, self.ai_settings)
    if preface_with_selection then
      chatgpt_viewer:update(string.format("%s %s", titleCaseSelection, answer))
    else
      chatgpt_viewer:update(string.format("%s %s", "", answer))
    end
  end)
end

function AskGPT:loadSettings()
  if not AskGPT.settings then
    AskGPT.settings = LuaSettings:open(self.settings_file)
    if not AskGPT.settings.data or not next(AskGPT.settings.data) then
      AskGPT.settings.data = { aidictionary = {} }
      self.updated = true
    end
  end

  self.ai_lua_settings = AskGPT.settings
  self.ai_settings = Settings.normalize(self.ai_lua_settings.data.aidictionary or {})
  self.ai_settings = Settings.apply_configuration_defaults(self.ai_settings, CONFIGURATION)
end

function AskGPT:onFlushSettings()
  if self.updated and self.ai_lua_settings then
    self.ai_lua_settings:saveSetting("aidictionary", Settings.normalize(self.ai_settings))
    self.ai_lua_settings:flush()
    self.updated = nil
  end
end

function AskGPT:saveAISettings(settings)
  self.ai_settings = Settings.normalize(settings)
  self.updated = true
  self:onFlushSettings()
end

function AskGPT:showInfo(text)
  UIManager:show(InfoMessage:new {
    text = text,
  })
end

function AskGPT:setActiveProfile(profile_id)
  self:saveAISettings(Settings.set_active_profile(self.ai_settings, profile_id))
  local profile = Settings.get_active_profile(self.ai_settings)
  self:showInfo(T(_("AI Dictionary profile set to %1."), profile.name))
end

function AskGPT:setActiveProvider(provider_id)
  local _, profile_id = Settings.get_active_profile(self.ai_settings)
  self:saveAISettings(Settings.update_profile(self.ai_settings, profile_id, {
    provider = provider_id,
  }))
  self:showInfo(T(_("AI Dictionary provider set to %1."), Settings.provider_label(provider_id)))
end

function AskGPT:editActiveProfile()
  local profile, profile_id = Settings.get_active_profile(self.ai_settings)

  self.settings_dialog = MultiInputDialog:new {
    title = _("AI Dictionary profile"),
    fields = {
      { text = profile.name or "", hint = _("Profile name") },
      { text = profile.base_url or "", hint = _("Base URL") },
      { text = profile.model or "", hint = _("Model") },
      { text = profile.api_key or "", text_type = "password", hint = _("API key") },
      { text = tostring(profile.max_tokens or ""), hint = _("Max tokens") },
      { text = profile.anthropic_version or "2023-06-01", hint = _("Anthropic version") },
    },
    buttons = {
      {
        {
          text = _("Cancel"),
          id = "close",
          callback = function()
            UIManager:close(self.settings_dialog)
          end,
        },
        {
          text = _("Apply"),
          callback = function()
            local fields = self.settings_dialog:getFields()
            self:saveAISettings(Settings.update_profile(self.ai_settings, profile_id, {
              name = fields[1],
              base_url = fields[2],
              model = fields[3],
              api_key = fields[4],
              max_tokens = fields[5],
              anthropic_version = fields[6],
            }))
            UIManager:close(self.settings_dialog)
            self:showInfo(_("AI Dictionary profile saved."))
          end,
        },
      },
    },
  }
  UIManager:show(self.settings_dialog)
  self.settings_dialog:onShowKeyboard()
end

function AskGPT:selectModel(model_id)
  local _, profile_id = Settings.get_active_profile(self.ai_settings)
  self:saveAISettings(Settings.update_profile(self.ai_settings, profile_id, {
    model = model_id,
  }))
  self:showInfo(T(_("AI Dictionary model set to %1."), model_id))
end

function AskGPT:showModelPicker(models)
  if type(models) ~= "table" or #models == 0 then
    self:showInfo(_("No loaded models. Use Load models from provider first, or enter the model manually."))
    return
  end

  local profile = Settings.get_active_profile(self.ai_settings)
  local buttons = {}
  for _, model_id in ipairs(models) do
    local current_model_id = model_id
    local text = current_model_id
    if profile.model == current_model_id then
      text = "[x] " .. current_model_id
    end
    table.insert(buttons, {
      {
        text = text,
        callback = function()
          if self.model_dialog then
            UIManager:close(self.model_dialog)
          end
          self:selectModel(current_model_id)
        end,
      },
    })
  end
  table.insert(buttons, {
    {
      text = _("Cancel"),
      callback = function()
        if self.model_dialog then
          UIManager:close(self.model_dialog)
        end
      end,
    },
  })

  self.model_dialog = ButtonDialog:new {
    title = _("Choose AI model"),
    buttons = buttons,
    rows_per_page = 8,
  }
  UIManager:show(self.model_dialog)
end

function AskGPT:showLoadedModels()
  local profile = Settings.get_active_profile(self.ai_settings)
  self:showModelPicker(profile.available_models or {})
end

function AskGPT:loadModelsForActiveProfile()
  local profile, profile_id = Settings.get_active_profile(self.ai_settings)

  if not NetworkMgr:isOnline() then
    self:showInfo(_("You are offline. Connect to the internet before loading models."))
    return
  end

  if not profile.api_key or profile.api_key == "" then
    self:showInfo(_("Enter an API key before loading models."))
    return
  end

  self:showInfo(_("Loading models from provider..."))
  UIManager:scheduleIn(0.01, function()
    local models, error_message = ModelLoader.fetch(profile)
    if not models then
      self:showInfo((error_message or _("Could not load models from provider.")) .. "\n\n" .. _("You can still enter the model manually."))
      return
    end

    self:saveAISettings(Settings.update_profile(self.ai_settings, profile_id, {
      available_models = models,
    }))
    self:showModelPicker(models)
  end)
end

function AskGPT:resetActiveProfile()
  local profile, profile_id = Settings.get_active_profile(self.ai_settings)
  UIManager:show(MultiConfirmBox:new {
    text = T(_("Reset %1 to its built-in defaults?"), profile.name or profile_id),
    choice1_text = _("Reset"),
    choice1_callback = function()
      self:saveAISettings(Settings.reset_profile(self.ai_settings, profile_id))
      self:showInfo(_("AI Dictionary profile reset."))
    end,
    choice2_text = _("Cancel"),
  })
end

function AskGPT:resetAllSettings()
  UIManager:show(MultiConfirmBox:new {
    text = _("Reset all AI Dictionary settings to their built-in defaults?"),
    choice1_text = _("Reset all"),
    choice1_callback = function()
      self:saveAISettings(Settings.reset_all())
      self:showInfo(_("AI Dictionary settings reset."))
    end,
    choice2_text = _("Cancel"),
  })
end

function AskGPT:addToMainMenu(menu_items)
  local profile_items = {}
  for _, profile_id in ipairs(Settings.profile_order()) do
    local current_profile_id = profile_id
    table.insert(profile_items, {
      text_func = function()
        return self.ai_settings.profiles[current_profile_id].name
      end,
      checked_func = function()
        return self.ai_settings.active_profile == current_profile_id
      end,
      keep_menu_open = true,
      callback = function()
        self:setActiveProfile(current_profile_id)
      end,
    })
  end

  local provider_items = {}
  for _, provider in ipairs(Settings.provider_options()) do
    local current_provider = provider.id
    local current_label = provider.label
    table.insert(provider_items, {
      text = current_label,
      checked_func = function()
        local profile = Settings.get_active_profile(self.ai_settings)
        return profile.provider == current_provider
      end,
      keep_menu_open = true,
      callback = function()
        self:setActiveProvider(current_provider)
      end,
    })
  end

  menu_items.aidictionary = {
    text = _("AI Dictionary"),
    sorting_hint = "more_tools",
    sub_item_table = {
      {
        text_func = function()
          return T(_("Active: %1"), Settings.summary(self.ai_settings))
        end,
        keep_menu_open = true,
        callback = function()
          self:showInfo(Settings.summary(self.ai_settings))
        end,
      },
      {
        text = _("Active profile"),
        sub_item_table = profile_items,
      },
      {
        text_func = function()
          local profile = Settings.get_active_profile(self.ai_settings)
          return T(_("Provider type: %1"), Settings.provider_label(profile.provider))
        end,
        sub_item_table = provider_items,
      },
      {
        text = _("Load models from provider"),
        keep_menu_open = true,
        callback = function()
          self:loadModelsForActiveProfile()
        end,
      },
      {
        text = _("Choose loaded model"),
        keep_menu_open = true,
        callback = function()
          self:showLoadedModels()
        end,
      },
      {
        text = _("Edit active profile"),
        keep_menu_open = true,
        callback = function()
          self:editActiveProfile()
        end,
      },
      {
        text = _("Reset active profile"),
        keep_menu_open = true,
        callback = function()
          self:resetActiveProfile()
        end,
      },
      {
        text = _("Reset all AI Dictionary settings"),
        keep_menu_open = true,
        separator = true,
        callback = function()
          self:resetAllSettings()
        end,
      },
    },
  }
end

function AskGPT:init()
  self:loadSettings()
  if self.ui and self.ui.menu then
    self.ui.menu:registerToMainMenu(self)
  end

  self.ui.highlight:addToHighlightDialog("aidictionary_1", function(_reader_highlight_instance)
    return {
      text = _("AI Explain"),
      enabled = Device:hasClipboard(),
      callback = function()
          self:Query(_reader_highlight_instance, "AI Explain", false,
            "I'm an advanced learner of English. I'm reading '%s' by '%s'. This is my highlighted text: \n'%s'\n" ..
            "This is the context where it appears: '...%s...'\n" ..
            "Explain it in the context/lore of the book, and help me understand it better. Keep your explanation concise and brief (under 50 words), and ask no questions at the end.")
      end,
    }
  end)

  self.ui.highlight:addToHighlightDialog("aidictionary_2", function(_reader_highlight_instance)
    return {
      text = _("AI English Explain"),
      enabled = Device:hasClipboard(),
      callback = function()
          self:Query(_reader_highlight_instance, "AI English Explain", false,
            "I'm an advanced learner of English. I'm reading '%s' by '%s'. This is my highlighted text: \n'%s'\n" ..
            "This is the context where it appears: '...%s...'\n" ..
            "Explain its meaning in simple understandable English. Keep your explanation brief and under 30 words.")
      end,
    }
  end)

  self.ui.highlight:addToHighlightDialog("aidictionary_3", function(_reader_highlight_instance)
    return {
      text = _("AI Dictionary"),
      enabled = Device:hasClipboard(),
      callback = function()
          self:Query(_reader_highlight_instance, "AI Dictionary", true,
            "I'm an advanced learner of English. I'm reading '%s' by '%s'. My selected text: \n'%s'\n"..
            "This is the context where it appears: '...%s...'\n" ..
            "ONLY for the selected text, give me an informative dictionary-style answer in this format ONCE and add nothing more:\n" ..
            "/[THE ONE most standard US pronunciation in phonetic alphabet]/\n\n" ..
            "Definition: [Definition in under 20 words]\n\n" ..
            "Synonyms: [Up to 3 synonyms, if any exists. If there are no synonyms skip this section]\n\n" ..
            "Etymology: [Helpful etymology in under 20 words]")
      end,
    }
  end)
end

return AskGPT
