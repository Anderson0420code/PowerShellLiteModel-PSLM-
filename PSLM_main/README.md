# PSLM

**Portable Small Language Model** is a USB-first, zero-install local AI control environment. It is designed to keep executable code, downloaded inference engines, and GGUF models on removable media while providing a private local inference server and an optional desktop automation workflow.

**Current beta: v0.0.8 — source-only release; no `.exe` included.**

Zero-install, air-gapped portable AI assistant and UI Automation click-agent. The source `Run.bat` workflow uses HTML; the standalone Windows executable provides a native desktop interface.

PSLM uses PowerShell for hardware detection and process orchestration, a local `llama-server` process for inference, and a restricted automation API for preview and approval-driven desktop actions.

![PSLM official mark](https://img.shields.io/badge/PSLM-Official%20Mark-1e7e34?style=for-the-badge)

## Core Principles

- **Zero install:** No required application installation on the host PC. The standalone app carries its PSLM-owned UI and code in the executable and extracts its local runtime beside itself.
- **Air-gapped operation:** Once downloaded, inference and the control interface can operate without cloud AI services.
- **Removable-media portability:** Remove the USB device to leave no runtime engine or model on the host.
- **Hardware adaptation:** Detect NVIDIA hardware and use the CUDA profile when `nvidia-smi` is available; otherwise use the CPU profile.
- **Official source-only distribution:** Runtime binaries and models are not stored in Git. A setup script guides acquisition from approved hosts.
- **Human approval:** Clicking, typing, shortcuts, and other state-changing automation require explicit confirmation.
- **Emergency stop:** Holding the Escape key prevents approved actions and aborts automation request handling.

## Repository Layout

```text
[USB_Drive]/
├── Run.bat
├── Start-AI-Daemon.ps1
├── Download-PSLMAssets.ps1
├── model_sources.txt
├── ui.html
├── models.json
├── sys_prompt.md
├── asset_paths.json     (created locally; selected engine/model paths)
├── LICENSE
├── README.md
├── pslm.log
├── movements.jsonl
├── bin_cpu/
├── bin_cuda/
└── models/
```

The source repository intentionally excludes engine binaries, GGUF models, temporary downloads, and runtime logs.

## Requirements

- Windows 10 or Windows 11
- Windows PowerShell 5.1 or PowerShell 7
- `.NET Framework` classes used by WPF, WinForms, and Windows UI Automation
- Optional NVIDIA GPU plus a CUDA-compatible `llama-server` build
- A GGUF model license that permits the intended use
- Sufficient RAM or VRAM for the selected model

CPU mode requires a CPU-compatible engine and a model such as a 1.5B–4B Q4_K_M GGUF. CUDA mode is intended for larger compatible engines and models such as 8B–12B Q4_K_M GGUF files. Exact compatibility depends on the llama.cpp release, Windows architecture, and GPU driver.

## Quick Start

1. Copy the complete PSLM source directory to a USB drive.
2. Double-click `Run.bat`.
   - When Microsoft Edge or Google Chrome is installed, PSLM opens `ui.html` in Chromium app mode.
   - The app window requests Traditional Chinese (`zh-TW`) and uses a compact 1280x800 window.
   - If no supported Chromium browser is installed, the page opens in the Windows default browser.
3. The daemon creates `bin_cpu`, `bin_cuda`, and `models` if they do not exist.
4. In **快速設定**, choose the matching `llama-server.exe` and `.gguf` model. The Windows file picker can browse the USB drive or any accessible local drive.
5. PSLM uses the selected files in place; it does not copy or move large files. After both are selected, the local inference server starts automatically.
6. To change computers, reconnect the storage and reselect files if a saved external path is no longer available.

Selections on the same drive as PSLM are saved as relative paths so they remain portable when a USB drive letter changes. Selections on another drive use absolute paths. Choices are saved locally in `asset_paths.json`, which is excluded from Git. Existing files in `bin_cpu`, `bin_cuda`, and `models/cpu-model.gguf` or `models/cuda-model.gguf` continue to work as defaults.

The browser chat and locally built native chat support attaching up to five local text files (128 KB combined per message), listing `.gguf` files in `models/`, and selecting a model. The currently selected model outside `models/` is also listed. Switching models restarts local inference. `sys_prompt.md` is loaded for each chat request (maximum 64 KB); edits apply to the next request. The low, standard, and high thinking settings set generation limits of 512, 1024, and 2048 tokens respectively; they do not enable hidden reasoning on models that do not support it. Attached contents are sent only to the local model and are included in the local chat history. The native implementation remains local-only and is not included in this source-only release.

The source HTML UI stores chat history in that browser's local storage. The standalone executable instead stores up to 12 recent messages in `PSLM_Runtime\chat-history.json` and theme/focus preferences in `PSLM_Runtime\ui-preferences.json`. Both histories remain on the computer and are not synchronized to a cloud service.

## Native standalone Windows application (local build)

The C# executable embeds the native desktop UI, a real console-based TerminalUI, Agent controls, local service script, asset downloader, configuration, and documentation. Chat, setup, RAG indexing, movement recording, PowerShell explanation, and approval-driven desktop actions run locally. The TerminalUI is an interactive text interface in a terminal, not a textbox inside the GUI.

The native chat also offers persistent light/dark themes, a focus mode, local chat-history controls, and a one-click copy action for the latest response. GitHub account linking uses GitHub CLI device sign-in; credentials remain managed by `gh`. These native-app controls complement the source HTML interface and do not add GitHub credentials to PSLM.

At startup the executable extracts its embedded PowerShell service and configuration into a `PSLM_Runtime` folder beside itself, starts the service without a visible console window, and shows the native UI. Open **TerminalUI** from the app's Tools tab, run `PSLM.exe --tui`, or run `PSLM.exe /start.pslm` from Command Prompt/Windows Terminal to use the TUI as the main interface. The TUI supports typed local file paths and safe allow-listed commands. Neither native mode uses a WebView, Edge, Chrome, or any other browser. The app needs a writable location for its runtime folder. `PSLM_installer.exe` embeds `PSLM.exe` and can install it without the project checkout; its desktop shortcut uses Ctrl+Alt+F to start the same TerminalUI command.

The app does not bundle `llama-server.exe` or GGUF weights. Those large third-party assets remain user-selected or are downloaded separately, so users can choose a compatible engine/model and comply with the applicable licenses. For an offline session, place or select those assets locally; no internet connection is required by the app itself once they are available. Windows PowerShell 5.1 and the Windows .NET Framework are used as OS components. The local packaging sources are in `test_code(not pushing)` and are intentionally excluded from this source-only beta; no `.exe` files are published.

The local native setup page shows detected RAM, CPU threads, NVIDIA GPU/VRAM, and conservative model-size suggestions. These measurements are estimates, not compatibility guarantees. Its opt-in asset downloader accepts direct HTTPS links from the approved GitHub/Hugging Face hosts, requires a 64-character SHA-256 supplied by the user, checks GGUF headers or engine archives, and does not overwrite existing assets. A matching checksum verifies downloaded bytes only when compared with a trusted publisher value; it is not a code signature.

The native app can import `.txt`, `.md`, `.csv`, `.json`, and `.log` project files into its local knowledge folder (20 MiB per file, 50 MiB per selection), rebuild the RAG index, show retrieved source references in chat, and export a Markdown transcript. **Data & Privacy** can create a user-selected ZIP backup of recent chat, UI preferences, and supported project files; restore requires confirmation, replaces matching data files, and rebuilds the knowledge index. Models, engines, credentials, MCP configuration, and logs are excluded. Its diagnostic report includes hardware and setup state but excludes prompts, conversation text, credentials, full paths, and log contents.

Desktop Agent actions and native MCP tool calls have bounded local JSONL audit logs. MCP servers are external programs that run with the Windows account's permissions; starting a server and calling a tool each require typed confirmation. Audit entries contain action/server/tool metadata and outcomes only, not prompt text or tool arguments. PSLM does not currently provide a signed self-updater: code-signing credentials and a release trust/update policy are prerequisites. Email account linking is not required for local features.

### Model Context Protocol (MCP)

`MCP_tools` contains a dependency-free PowerShell stdio server for local status, chat, RAG search, and read-only terminal commands. The locally built native executable includes `--mcp-server` mode and can connect to user-configured MCP stdio servers written in any language; each client call requires the operator to type `APPROVE`. MCP does not expose Git writes, PowerShell execution, or desktop automation. The C# packaging source and EXE are not included in this public source-only bundle. See [MCP_tools/README.md](MCP_tools/README.md) for setup and configuration.

### Review a PowerShell script before running it

Use **PowerShell 程式解說** to select a `.ps1` file inside the PSLM project. The local model analyzes the script as untrusted text and describes its purpose and visible side effects; it does not execute the script. Review both the explanation and the displayed source before selecting **我已檢查，執行此腳本**. A second native Windows confirmation is required. PSLM rechecks the script SHA-256 and project path, then opens a visible PowerShell window without bypassing the Windows execution policy. Scripts outside the project, changed after review, or linked through symbolic links/junctions are rejected.

The inference health endpoint is available at `http://127.0.0.1:8080/health`. The daemon management API is bound only to `http://127.0.0.1:8091`; the native executable keeps its random API token in process memory and does not expose a URL or browser page.

## Downloading Official Assets

`Download-PSLMAssets.ps1` accepts HTTPS URLs only and restricts downloads to GitHub, GitHub Release asset hosts, Hugging Face, and Hugging Face CDN hosts. Supply a complete 64-character SHA-256 value whenever one is published by the provider.

Download a CPU engine release:

```powershell
.\Download-PSLMAssets.ps1 `
  -Asset engine-cpu `
  -Url "https://github.com/ggerganov/llama.cpp/releases/download/<tag>/<release>.zip" `
  -Sha256 "<64-character-SHA256>" `
  -Extract
```

Download a CUDA engine release:

```powershell
.\Download-PSLMAssets.ps1 `
  -Asset engine-cuda `
  -Url "https://github.com/ggerganov/llama.cpp/releases/download/<tag>/<release>.zip" `
  -Sha256 "<64-character-SHA256>" `
  -Extract
```

Download a CPU or CUDA model:

```powershell
.\Download-PSLMAssets.ps1 `
  -Asset model-cpu `
  -Url "https://huggingface.co/<owner>/<repo>/resolve/main/<file>.gguf" `
  -Sha256 "<64-character-SHA256>"
```

The downloader deletes a downloaded file after a hash mismatch and does not silently accept it. If no published hash is available, independently verify the provider's checksum through a trusted channel before use.
Downloads use unique temporary files and are cleaned up after success or failure. Redirect destinations must also use an approved host. Engine archives must contain `llama-server.exe` and are installed only from `.zip` files.

## Hardware Profiles

At startup, PSLM checks `nvidia-smi.exe`. A successful result selects the CUDA profile. Otherwise, PSLM selects the CPU profile and starts `llama-server` with GPU offload disabled.

The selected profile changes:

- the engine directory inspected by the daemon;
- the filename and model location requested at startup;
- the GPU layer count passed to llama.cpp;
- the status information displayed in `ui.html`.

Changing hardware after startup may require restarting the daemon.

## NPU and Hybrid Acceleration

PSLM detects Windows-recognized Neural Processing Units by inspecting `Win32_PnPEntity` names for terms such as NPU, Neural Processing, AI Boost, Versal, or Intel AI. Detection is advisory: it does not assume that a particular vendor runtime or llama.cpp build can execute a model on the NPU.

The default hardware policy is represented in `models.json`:

- `preferredMode: hybrid`
- `npuEnabled: true`
- `embeddingDevice: npu`
- `generationDevice: cuda`
- `cpuFallback: true`

In the current zero-dependency implementation:

- GPU generation remains owned by the installed llama.cpp CUDA or CPU engine.
- RAG indexing and search use the local CPU process.
- An NPU is reported and reserved as an embedding target for future Windows ML or DirectML integration.
- CUDA takes priority for generation when an NVIDIA GPU is available.
- NPU hybrid mode is selected when no NVIDIA GPU is found but an NPU is recognized.
- CPU-only mode remains the guaranteed fallback.

The hybrid policy is intentionally conservative. It does not claim NPU acceleration until an NPU-specific embedding runtime and kernel are installed and verified. This avoids presenting detection as end-to-end acceleration.

## Local RAG Knowledge Base

Place private knowledge files in the `knowledge/` directory. PSLM recursively supports `.txt`, `.md`, `.csv`, `.json`, and `.log` files.

At startup and through `POST /rag/index`, PSLM:

1. reads supported text files from removable media;
2. uses Lite Paragraph Cutter to keep paragraph boundaries, split on English and Chinese sentence punctuation, and pack text into length-capped chunks;
3. records source filename and chunk number;
4. writes a local JSON index to `rag/index.json`;
5. ranks relevant chunks with lightweight query-term and exact-phrase matching, including CJK bigram matching.

The daemon augments chat completion requests with the highest-ranked chunks and instructs the model to cite source file and chunk values. No embedding service, vector database, or BM25 index is required. Chunking and retrieval are portable, deterministic, and fully local.

For a larger knowledge base or stronger semantic retrieval, replace `Search-RagIndex` with a local ONNX, DirectML, Windows ML, or llama.cpp embedding backend. The HTTP and citation interfaces can remain unchanged.

## TerminalUI (native TUI)

The standalone executable opens a keyboard-driven, console-based TerminalUI from the Tools tab, with `PSLM.exe --tui`, or with `PSLM.exe /start.pslm`. The installer creates a desktop shortcut by default; pressing Ctrl+Alt+F starts that TUI. It includes local chat, typed engine/model paths, local RAG indexing, movement recording, approval-first Agent actions, PowerShell explanation, and the restricted command prompt. It does not execute arbitrary PowerShell, invoke `Invoke-Expression`, or run `cmd.exe`.

Supported read-only commands include:

- `pwd` or `Get-Location`
- `ls [path]`, `dir [path]`, or `Get-ChildItem [path]`
- `cat <path>`, `type <path>`, or `Get-Content <path>`
- `git status`
- `git log`
- `git diff`
- `history`
- `help`

The command prompt accepts these commands directly in the terminal:

```text
help
pwd
ls
git status
```

The HTML source interface has a separate quick-command prompt; that is not the native executable's TerminalUI.

The following Git operations are state-changing and require Human-in-the-Loop approval:

- `git add .`
- `git commit -m "<message>"`
- `git push`

Git commits use the configured Git identity (`user.name` and `user.email`) when available; otherwise PSLM uses the fallback identity `PSLM User <pslm@localhost>`.

The HTML TerminalUI and native desktop app include GitHub account linking for HTTPS Git authentication. They require the GitHub CLI (`gh`) and open GitHub's device sign-in in a separate console and browser. GitHub CLI manages the credentials; PSLM does not read or store access tokens. Review the GitHub account and repository before approving `git push`.

Terminal file access is resolved beneath the PSLM USB directory. Shell expansion characters, command chaining, arbitrary executable names, redirection, and paths outside the project are rejected. Every command and output summary is appended to `terminal.jsonl`, which is excluded from Git and may contain sensitive filesystem names or output.

## Local API

The local management API exposes a small loopback-only interface:

| Method | Path | Purpose |
|---|---|---|
| `GET` | `/status` | Report hardware profile, resource state, and movement recorder state |
| `POST` | `/setup/select` | Open a native file picker for the active profile's engine or GGUF model |
| `POST` | `/setup/path` | Validate a typed local engine or GGUF model path for the active profile |
| `POST` | `/powershell/explain` | Select a project-local PowerShell script and request a static explanation from the local model |
| `POST` | `/powershell/explain-path` | Validate a typed project-local PowerShell path and request a static explanation |
| `POST` | `/powershell/run` | Request human approval and launch an unchanged, recently reviewed project script |
| `POST` | `/completion` | Forward an OpenAI-compatible chat request to local llama.cpp |
| `POST` | `/search` | Perform a zero-dependency local DuckDuckGo HTML search request |
| `POST` | `/action` | Preview or execute an allowlisted automation action |
| `POST` | `/agent/scan` | Scan controls from the foreground window for the Agent UI |
| `POST` | `/recording` | Start or stop full cursor movement recording |
| `POST` | `/rag/index` | Build the local knowledge index from `knowledge/` |
| `POST` | `/rag/search` | Search indexed knowledge with lightweight term/phrase matching |
| `POST` | `/terminal` | Run an allowlisted read-only command or approved Git operation |
| `GET` | `/github/status` | Check whether GitHub CLI is installed and authenticated |
| `POST` | `/github/link` | Start GitHub CLI device login using HTTPS Git credentials |
| `POST` | `/shutdown` | Stop the local service when the native application closes |

At each start, the native executable generates a cryptographically random session token and passes it to its local service through the child process environment. The service copies it into memory and clears the environment variable before launching the inference engine. All management requests require the `X-PSLM-Token` header; the token is not written to disk or logs. The service remains bound to loopback and shuts down with the native application. The token protects against ordinary cross-origin requests, but is not a defense against local malware or other processes running as the same user. Do not expose port 8091 to other network interfaces or a firewall.

## Desktop Automation Safety

Automation preview scans controls in the current foreground window through Windows UI Automation. It returns control names, types, and bounding rectangles.

The supported action types are:

- `preview`: list visible supported controls; no state change;
- `click`: move to coordinates and perform a left click;
- `type`: move to coordinates, click once, and send text;
- `shortcut`: send a command from a strict shortcut allowlist.

Before a write action, PSLM opens a red topmost preview and a native approval dialog. Only **Approve** executes the action; Reject and Abort do not. The red preview is coordinate-based and should be visually verified by the operator.

The **Agent 桌面操作** panel is connected to the authenticated API: choose **掃描目前視窗**, switch to the target application within two seconds, then choose a visible button. PSLM rechecks the target window and button bounds, outlines it in red, and waits for native human approval before clicking.

For explicitly requested button clicks, `/completion` also supplies scanned foreground controls to the model. The model may return a structured `PSLM_ACTION` directive naming one exact visible button; PSLM rescans and requires a unique match, outlines that control in red, and waits for native human approval. No model directive can bypass this approval or request arbitrary coordinates.

The allowlist does not include arbitrary shell commands, application launches, or unrestricted key sequences. Sending text is still potentially sensitive because it can trigger application behavior, submit forms, or modify files. Never approve an action outside your intent.

## Escape Emergency Stop

Holding or pressing Escape is checked through `GetAsyncKeyState` before approval and immediately before execution. Escape may be used to abort the whole daemon interaction, including background movement recording.

The Escape stop is a convenience control, not a substitute for platform isolation, antivirus protection, or operator supervision.

## Full Movement Recording

The **Record Full Movements** control in `ui.html` enables opt-in cursor telemetry. While active, PSLM samples the current cursor position every 25 milliseconds and writes only changed positions as JSON Lines to:

```text
movements.jsonl
```

Each record contains a timestamp, X coordinate, Y coordinate, ESC state, and event type. Recording creates these event types:

- `recording_started`;
- `cursor_moved`;
- `recording_stopped`.

Recording is disabled at startup, can be stopped from the UI, and is stopped automatically when the daemon exits. Movement logs may reveal private on-screen activity and should be treated as sensitive. Delete logs when no longer needed and do not upload them to third-party services.

## Web Search

The `/search` endpoint requests DuckDuckGo's HTML result page and extracts a small set of result titles. This is a convenience integration only:

- it sends the query to DuckDuckGo;
- it does not run in a completely offline mode;
- it does not verify every source or fact;
- AI-generated summaries must be checked against original sources.

## Local Conversation

The control UI forwards chat payloads to the standard llama.cpp OpenAI-compatible chat endpoint:

```text
http://127.0.0.1:8080/v1/chat/completions
```

No chat data is sent to a PSLM cloud API. The only network services involved are the explicitly configured web search and asset download operations.

## Runtime Logs

- `pslm.log`: daemon startup, inference process, API, and error events
- `movements.jsonl`: opt-in full cursor position event recording

Both logs remain on the removable media. They are not deleted automatically by startup.

## Security Model

PSLM should not be used as an authority for unattended actions. It is a local automation scaffold intended for reviewed workflows.

Before distribution, operators should:

1. verify engine and model checksums;
2. review model license and redistribution restrictions;
3. test with a disposable profile;
4. inspect the downloaded archive contents;
5. keep movement and system logs private;
6. remove the USB device after use;
7. never approve shell-like, destructive, or credential-related actions.

## Official Branding

The official green-and-black PSLM mark is used in `ui.html` as a header brand block and a large sidebar logo. The browser favicon uses the complete vector mark supplied with the project. Reuse of the mark should preserve the dark center, green border, and exact PSLM lettering.

## License

See [LICENSE](LICENSE). Third-party llama.cpp binaries, GGUF models, and downloaded libraries remain subject to their own upstream licenses and redistribution terms.
