# Documentation

Keep detailed operator documentation in this directory. The root `README.md` is the entry point, `ROADMAP.md` tracks progress, and `AGENTS.md` contains agent instructions.

- [Song-generation jobs and runners](song-generation-jobs.md): shared format, per-tool flavors, YAML configuration lookup, and execution behavior.
- [Local tool service](tool-service.md): authenticated REST, browser UI, and MCP; persistent jobs, setup, downloads, diagnostics, and testing.
- [Optional manual installations](optional-manual-installations.md): tools to install independently when wanted, including WavePrompt and its overlap with YuE2.
- [Bootstrap foundation](bootstrap.md): setup, configuration, commands, validation, and recovery.
- [Fresh-machine test guide](fresh-machine-test.md): detailed prerequisite setup, first run, repairs, rerun verification, and failure reporting.
- [YuE integration](tools/yue.md): native Windows installation, pinned models, Markdown jobs, validation and recovery.
- [ACE-Step 1.5 integration](tools/ace-step.md): quality-first XL SFT installation, pinned models, Markdown jobs, validation and recovery.
- [MiniMax Music 3 integration](tools/minimax-music3.md): quality-first Diffusers runtime, shared model artifacts, Markdown jobs, and recovery.
- [Basalt integration](tools/basalt.md): pinned Windows release, isolated portable CUDA runtime, shared Gemma starter model, local server and recovery.

As implementation progresses, add guides for:

- Initial setup and reconstruction after reinstalling Windows.
- Configuration, profiles, and common commands.
- Adding tools, models, and user repositories.
- Validation, troubleshooting, logs, and recovery after interrupted installs.
- Individual tools under `docs/tools/<tool>.md`, covering prerequisites, model storage, installation, validation, and updates.

Document commands when they exist and have been verified. Track proposed behavior in the [roadmap](../ROADMAP.md).
