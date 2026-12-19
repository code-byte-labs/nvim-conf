local dap = require("dap")

local launch_pending = false

local function resolve_rust_program(config, on_config)
  if config.request ~= "launch" or config.program then
    on_config(config)
    return
  end
  if launch_pending then
    return
  end

  local root = vim.fs.root(0, "Cargo.toml")
  if not root then
    vim.notify("No Cargo.toml found for the current buffer", vim.log.levels.ERROR)
    return
  end
  root = vim.uv.fs_realpath(root) or root
  local source = vim.api.nvim_buf_get_name(0)
  source = vim.uv.fs_realpath(source) or source

  launch_pending = true
  local started, err = pcall(
    vim.system,
    { "cargo", "metadata", "--no-deps", "--format-version=1" },
    { cwd = root, text = true },
    vim.schedule_wrap(function(result)
      launch_pending = false
      if result.code ~= 0 then
        vim.notify("Cargo metadata failed:\n" .. vim.trim(result.stderr or ""), vim.log.levels.ERROR)
        return
      end

      local ok, metadata = pcall(vim.json.decode, result.stdout)
      if not ok or type(metadata) ~= "table" or type(metadata.target_directory) ~= "string" then
        vim.notify("Could not read Cargo metadata", vim.log.levels.ERROR)
        return
      end

      local manifest = vim.fs.joinpath(root, "Cargo.toml")
      local package = vim.iter(metadata.packages):find(function(pkg)
        return pkg.manifest_path == manifest
      end)
      local packages = package and { package }
        or vim.tbl_filter(function(pkg)
          return vim.tbl_contains(metadata.workspace_default_members, pkg.id)
        end, metadata.packages)

      -- shortcut: 只查找本机 debug 产物，其他 profile 或目标平台可用显式 program。
      local debug_dir = vim.fs.joinpath(metadata.target_directory, "debug")
      local binaries, matching = {}, {}
      for _, pkg in ipairs(packages) do
        for _, target in ipairs(pkg.targets) do
          if target.kind[1] == "bin" then
            local binary = { name = target.name, path = vim.fs.joinpath(debug_dir, target.name) }
            table.insert(binaries, binary)
            if target.src_path == source then
              table.insert(matching, binary)
            end
          end
        end
      end
      binaries = vim.tbl_filter(function(binary)
        return vim.fn.executable(binary.path) == 1
      end, #matching > 0 and matching or binaries)

      local function launch(binary)
        if binary then
          config.program = binary.path
          config.cwd = config.cwd or root
          on_config(config)
        end
      end

      if #binaries == 0 then
        vim.notify("No built Rust binary in " .. debug_dir .. ". Run cargo build first.", vim.log.levels.ERROR)
      elseif #binaries == 1 then
        launch(binaries[1])
      else
        vim.ui.select(binaries, {
          prompt = "Rust binary:",
          format_item = function(binary)
            return binary.name
          end,
        }, launch)
      end
    end)
  )
  if not started then
    launch_pending = false
    vim.notify("Could not start Cargo: " .. tostring(err), vim.log.levels.ERROR)
  end
end

dap.adapters.codelldb = {
  type = "server",
  host = "127.0.0.1",
  port = "${port}",
  -- LLDB 首次加载和启动目标都可能超过 nvim-dap 的默认等待时间。
  options = { max_retries = 40, initialize_timeout_sec = 15 },
  executable = {
    command = vim.fn.stdpath("data") .. "/codelldb/extension/adapter/codelldb",
    args = { "--port", "${port}" },
  },
  enrich_config = resolve_rust_program,
}

dap.configurations.rust = {
  {
    type = "codelldb",
    request = "launch",
    name = "Debug Cargo project",
  },
}
