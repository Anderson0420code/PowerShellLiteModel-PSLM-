# PSLM MCP Tools

PSLM provides a Model Context Protocol (MCP) server over stdio. It exposes local
status, chat, RAG search, and a fixed read-only terminal allowlist. It does not
expose Git writes, PowerShell execution, desktop clicks, or other state-changing
actions.

## Run from the source bundle

Use Windows PowerShell 5.1:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\MCP_tools\PSLM-McpServer.ps1
```

The server reads and writes newline-delimited JSON-RPC on standard input and
standard output. It does not print banners to stdout. The local inference server
must be running for `pslm_chat`; status and the other read-only tools remain
available without it.

The locally built native executable also has a `--mcp-server` mode. Its
embedded PowerShell server runs as a child process; the executable forwards
only MCP protocol messages over stdio. The C# packaging source and executable
are not included in the public v0.0.8 source bundle.

## Built-in tools

- `pslm_status` — local inference health and RAG-index availability.
- `pslm_chat` — send one prompt to the local model.
- `pslm_rag_search` — search indexed local knowledge.
- `pslm_terminal_read` — `pwd`, `ls`, `cat`, `git status`, `git log`, or
  `git diff` (summary only). File paths must remain inside PSLM.

## Connect user-written MCP servers in the native app

The local native TerminalUI can connect to external MCP stdio servers. On first
run, PSLM creates `PSLM_Runtime\MCP_tools\servers.json` from
`servers.example.json`. Add each server there and choose option 9 in
TerminalUI, or use the native app's **Open MCP Client** button. A configured
server starts only when selected. The client first asks the operator to type
`RUN`; after listing tools, it requires `APPROVE` before every tool call.
External servers run with the Windows account's permissions and may have
side-effects. The native C# client and EXE are local-only and are not part of
the public v0.0.8 source bundle.

Example configuration:

```json
{
  "servers": [
    {
      "name": "My Python tools",
      "command": "python",
      "args": ["C:\\path\\to\\my_mcp_server.py"],
      "workingDirectory": "C:\\path\\to",
      "enabled": true
    }
  ]
}
```

`command` is launched directly without a shell. `args` must be a JSON string
array. Relative working directories resolve beneath `PSLM_Runtime`. External
servers can be written in any language with an MCP stdio implementation. Keep
secrets out of this JSON file; use environment variables and refer to them with
`%VARIABLE_NAME%` in an `env` value. Treat every configured server as code
running with your Windows account's permissions.

The native client writes `PSLM_Runtime\mcp-audit.jsonl` and rotates one prior
file when the log exceeds 2 MiB. The daemon separately records desktop action
types and outcomes in `agent-audit.jsonl` with the same size bound. These logs
contain timestamps and action/server/tool metadata only; they do not contain
prompts, tool arguments, action text, or tool results. The native client refuses
to call a tool if it cannot record the approval event.
