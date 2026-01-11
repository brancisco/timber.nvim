local M = {}

M.autocmd_group = vim.api.nvim_create_augroup("timber_87253", { clear = true })

function M.setup(opts)
  if opts.on then
    M.on = opts.on
  end
  if opts.logfile then
    M.logfile = opts.logfile
  end
  if opts.cleanup then
    M.cleanup = opts.cleanup
    create_cleanup_autocmd()
  end
  return M
end

function cleanup()
  for _, logger in ipairs(M.loggers) do
    if logger.cleanup and vim.fn.filereadable(logger.logfile) then
      os.remove(M.logfile)
    end
  end
end

function create_cleanup_autocmd()
  vim.api.nvim_create_autocmd("VimLeave", {
    desc = "Check if there are any files to clean up.",
    group = M.autocmd_group,
    callback = cleanup
  })
end

function M:new(o)
  o = o or {}
  setmetatable(o, self)
  self.__index = self
  -- Keep a reference to each created logger.
  table.insert(M.loggers, o)
  return o
end

local Mode = {
  OFF = 'off',
  FILE = 'file',
  CONSOLE = 'console',
  BOTH = 'both',
}

local ReverseLogLevel = (function()
  local reversed_levels = {}
  for k, v in pairs(vim.log.levels) do
    reversed_levels[v] = k
  end
  return reversed_levels
end)()

M.on = false
M.mode = Mode.FILE
M.datefmt = "%Y-%m-%d %H:%M:%S"
M.prefix = nil
M.loggers = {}
M.cleanup = false

local function create_logfile_if_not_set()
  if M.logfile == nil then
    M.logfile = vim.fn.tempname()
  end
end

local function get_debug_info(info)
  local text = info.source
  if info.name ~= nil then
    text = text .. ':' .. info.name
  end
  return text
end

local function log(self, msg, level)
  -- TODO(brandonaguirre): Add ability to add custom # of brackets "[%s]"
  -- depending on how many non nil args there are.
  local strfmt = "%s [%s] [%s] [%s]:\n %s\n"
  local log_msg = strfmt:format(
    os.date(self.datefmt),
    ReverseLogLevel[level],
    self.prefix,
    get_debug_info(debug.getinfo(3, "Sn")),
    msg)

  local function do_log()
    if self.mode == Mode.FILE or self.mode == Mode.BOTH then
      create_logfile_if_not_set()
      local log_directory = vim.fn.expand(M.logfile .. ':p:h')
      vim.fn.system({'mkdir', '-p', log_directory})
      local file, err_msg = io.open(self.logfile, 'a')
      if file ~= nil then
        file:write(log_msg)
        file:close()
      else
        vim.notify(vim.inspect(err_msg), vim.log.levels.ERROR)
      end
    end
    if self.mode == Mode.CONSOLE or self.mode == Mode.BOTH then
      vim.notify(log_msg, level)
    end
  end

  if vim.in_fast_event() then
    vim.schedule(do_log)
  else
    do_log()
  end
end

local function unpack_to_printable(...)
  local args = {}
  for _, arg in pairs(unpack({ ... })) do
    table.insert(args, vim.inspect(arg))
    -- if arg == nil or type(arg) == 'table' then
    --   table.insert(args, vim.inspect(arg))
    -- else
    --   table.insert(args, arg)
    -- end
  end
  return unpack(args)
end

for key, level in pairs(vim.log.levels) do
  M[key:lower()] = function(self, msg, ...)
    if M.on then
      if type(msg) == 'string' then
        msg = msg:format(unpack_to_printable({ ... }))
      elseif type(msg) == 'table' then
        msg = vim.inspect(msg)
      end
      log(self, msg, level)
    end
  end
end

return M
