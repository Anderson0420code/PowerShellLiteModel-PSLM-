26-11-19-01:repo start
26-11-21-01:basic pushed
26-11-22-01:hybrid/npu(detect-only)/RAG finished
26-11-22-02:beta(v0.0.1)published
26-11-25-01:fixed Download-PSLMAssets.ps1 temporary-file collisions, partial-download cleanup, redirect-host validation, archive validation, and missing llama-server.exe detection
26-11-25-02:replaced BM25 RAG splitting/ranking with Lite Paragraph Cutter, added CJK-aware lightweight matching, modernized responsive UI styling
26-11-25-03:packaged and published beta v0.0.2 source bundle
26-11-25-04:added GUI file selection for in-place engine/model paths, portable path persistence, and safer quick-command TerminalUI for beta v0.0.3
26-11-26-01:secured local management API with per-start random token and file-origin CORS, escaped SendKeys literals, split Chinese RAG punctuation, resolved Git identity dynamically, and added scanned button actions with mandatory red-outline approval
26-11-26-02:connected the UI Agent panel to authenticated scan/click APIs, added two-second target-window handoff, revalidated target bounds before approved clicks, and surfaced Agent/API/model connection failures in the UI for beta v0.0.4
26-11-26-03:added static local-AI PowerShell explanations with project-path and SHA-256 review checks plus explicit native execution approval, and created local launcher/installer C# sources and test executables (not included in Git)
26-11-27-01:expanded the local-only installer with final-folder selection, CPU/RAM/NVIDIA detection, optional confirmed GGUF pre-download with redirect/hash/header/free-space checks, cancellable progress, optional desktop shortcut and launch, and safer existing-file handling; built installer EXE, kept C# sources and EXEs unpushed
26-11-27-02:hardened the asset downloader to check HTTPS and the exact approved host before every redirect request, and added verified Hugging Face storage CDN hosts
26-11-27-03:refreshed ui.html with the full PSLM mark, accessible motion and responsive chat, animated local-model thinking and recording states, in-memory conversation context with copy/clear controls, plus persistent theme and focus modes; embedded the PSLM mark as the icon in local launcher and installer builds
26-11-28-01:restored the shared preview to desktop dimensions, moved the app-style conversation view above TerminalUI, and added timestamped local chat transcript persistence with explicit clear behavior; documented browser-local privacy
26-11-28-02:debugged the v0.0.5 source bundle with PowerShell parsing, C# installer compilation, browser chat persistence/clear and responsive-layout checks; prepared a source-only beta release with no executable or test_code directory
26-11-28-03:rewrote the local C# launcher to embed PSLM UI, daemon, downloader, configuration, docs and license, extract to a controlled sibling runtime directory and launch the agent without a source checkout; verified all 9 embedded resources and repeat extraction, added a reproducible build command, excluding engine/model binaries
26-11-28-04:replaced the standalone browser launcher with a native WinForms chat/setup/Agent/TerminalUI/PowerShell-review app; passed a random API token to a hidden local daemon and cleared it from the process environment before inference launch, disabled browser launch for the native client, added orderly shutdown, and made the installer embed the standalone executable for source-independent installation
26-11-28-05:replaced the executable's faux TerminalUI textbox with an interactive console TUI accessible from the native app or `PSLM.exe --tui`; added terminal-path setup and PowerShell review API routes so TUI workflows stay in the terminal, without changing ui.html
26-11-28-06:added `/start.pslm` as a TUI launch argument and configured the installer-created desktop shortcut to start it with Ctrl+Alt+F; defaulted shortcut creation on while preserving any existing desktop PSLM shortcut
26-11-29-01:normal bug-fix v0.0.6: corrected the standalone build script's source-root resolution, restored the repository's root-level source layout, and added GitHub CLI device account linking beside the Git prompt
26-11-29-02:published beta v0.0.7 with PSLM's local AI, RAG, Agent, GitHub account-linking, and refreshed UI features; source-only, with no C# packaging source or executable included
26-11-29-03:added source-only MCP stdio server with local status, chat, RAG search, and read-only terminal tools; external MCP servers are configurable in the native client with per-call approval
