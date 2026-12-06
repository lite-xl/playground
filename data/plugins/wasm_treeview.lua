--mod-version:4

-- This plugin adds context menu entries to treeview.

local core = require "core"
local config = require "core.config"
local command = require "core.command"

if config.plugins.treeview == false then
    return
end

local ContextMenu = require "core.contextmenu"
local treeview = require "plugins.treeview"

-- if treeview size is larger than 40% of the screen, hide the thing by default
local core_init = core.init
function core.init()
    core_init()
    local w = system.get_window_size(core.window)
    treeview:set_target_size("x", math.min(config.plugins.treeview.size, w / 100 * 40))
end

-- gets the current treeview item
local function treeitem()
    return treeview.hovered_item or treeview.selected_item
end

-- customize the context menu: drop "Open in System" and add upload/download entries
local old_on_context_menu = treeview.on_context_menu
function treeview:on_context_menu(...)
    local args = { old_on_context_menu(self, ...) }
    local menu = args[1]
    local items = {}
    for _, item in ipairs(menu.items) do
        if item.command ~= "treeview:open-in-system" then
            -- also drops the divider that followed the removed entry
            if not (#items == 0 and item == ContextMenu.DIVIDER) then
                items[#items + 1] = item
            end
        end
    end
    local item = treeitem()
    if item and item.type == "dir" then
        table.insert(items, ContextMenu.DIVIDER)
        table.insert(items, { text = "Upload Files", command = "wasm-treeview:upload-files" })
        table.insert(items, { text = "Upload Folder", command = "wasm-treeview:upload-directory" })
        table.insert(items, ContextMenu.DIVIDER)
        table.insert(items, { text = "Download Folder", command = "wasm-treeview:download-directory" })
    elseif item and item.type == "file" then
        table.insert(items, ContextMenu.DIVIDER)
        table.insert(items, { text = "Download File", command = "wasm-treeview:download-file" })
    end
    menu.items = items
    return table.unpack(args)
end

-- register commands to download files
command.add(
    function()
        local item = treeitem()
        return item ~= nil and core.active_view == treeview and item.type == "dir", item
    end,
    {
        ["wasm-treeview:download-directory"] = function(item)
            command.perform("wasm:download-directory", item.abs_filename)
        end,
        ["wasm-treeview:upload-directory"] = function(item)
            command.perform("wasm:upload-directory", item.abs_filename)
        end,
        ["wasm-treeview:upload-files"] = function(item)
            command.perform("wasm:upload-files", item.abs_filename)
        end
    }
)

command.add(
    function()
        local item = treeitem()
        return item ~= nil and core.active_view == treeview and item.type == "file", item
    end,
    {
        ["wasm-treeview:download-file"] = function(item)
            command.perform("wasm:download-file", item.abs_filename)
        end
    }
)
