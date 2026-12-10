# Basalt

Native Windows x64 local LLM server, pinned to the official **v0.7.2** release and its GitHub SHA-256 digest. The `llm` profile installs Basalt and a Gemma 4 12B F8 starter pack. `full` includes `llm`; the default `music` profile remains music-only.

```powershell
just plan llm
just bootstrap llm
just doctor llm
just basalt
```

Individual repair commands:

```powershell
just plan-tool basalt
just install basalt
just models basalt
just validate basalt
```

## Requirements and storage

Windows 10 1903+ x64 (Windows 11 preferred), an NVIDIA Blackwell sm_120 GPU, and an R580-or-newer compatible NVIDIA driver. The workstation's RTX 5070 Ti 16 GB, driver 610.62 and 64 GB RAM meet these requirements. The driver is a machine prerequisite; this adapter detects it but does not install/upgrade it. No WSL, compiler or system CUDA toolkit is needed for this prebuilt integration.

The release imports MSVCP140/VCRUNTIME140 DLLs. The `llm` profile declares the Microsoft Visual C++ x64 redistributable (14.44 or newer, matching the VS 2022 build requirement). The package probe checks its installed registry version. A missing machine runtime follows the existing elevation path: `bootstrap.ps1 -MachineOnly` from an administrator shell, then resume bootstrap from a normal shell. Installed newer compatible runtimes are retained. See [Microsoft's runtime compatibility requirements](https://learn.microsoft.com/en-us/cpp/windows/latest-supported-vc-redist).

Python 3.12.11 is acquired through uv. The frozen environment includes upstream's pinned server requirements plus CUDA runtime 13.0.96 and cuBLAS 13.0.2.14 Windows wheels. Only the Basalt process and its children receive their DLL directories on PATH. No global pip installation or permanent CUDA PATH changes are needed.

Allow at least 18 GiB free for the 13.4 GiB pack, runtime, download cache and extraction; logs and additional models need more. The starter uses 8,192 context tokens, fp8 KV, one GPU and a 1,024 MiB VRAM reserve. Close other GPU workloads before serving. Actual usable context depends on free VRAM. The pack is text-only; image/video support is not configured.

Paths derive from the configured workspace root (`AI_WORKSPACE_ROOT` overrides it):

- `apps/basalt/v0.7.2/`: verified release plus `.venv`.
- `models/llm/basalt/`: shared, pinned model; no duplicate model cache.
- `cache/basalt/`: release archive and resumable partial download.
- `cache/basalt/home/.cache/basalt/`: upstream model metadata and engine logs. The launcher sets USERPROFILE only for its process and children, then restores it; the Windows user profile is unchanged.
- `cache/uv/`, `cache/huggingface/`: shared dependency/provider state.
- `logs/basalt-*.log`: runtime installation and foreground server transcripts; model reconciliation uses `logs/models-basalt-*.log`.

## Configuration and use

`config/tools.yaml` declares the release, Python and server settings; `config/models.yaml` declares the model repository, immutable revision, exact bytes and SHA-256. `just basalt` regenerates `workspace-config.json` inside the installed application from the manifest, with relative model paths. Edit the manifest rather than that generated file. After moving a workspace, run `just install basalt` to reconcile the Python environment; virtual environments are reconstructible, not guaranteed portable as copied bytes.

The foreground server binds only to `127.0.0.1:18080`. Stop with Ctrl+C. It exposes OpenAI-compatible `/v1/models` and `/v1/chat/completions`, and Anthropic-compatible APIs. Inspect `/health` after launch. It is independent of the music tool service; it is not automatically launched at login or by bootstrap.

```powershell
Invoke-RestMethod http://127.0.0.1:18080/v1/models
$body = @{ model = 'Gemma 4 12B'; messages = @(@{role='user'; content='Say hello.'}); max_tokens=32; reasoning_effort='none' } | ConvertTo-Json -Depth 5
# Use the model id reported by /v1/models if it differs.
Invoke-RestMethod http://127.0.0.1:18080/v1/chat/completions -Method Post -ContentType application/json -Body $body
```

## Validation and recovery

`just status llm` checks runtime files and model size. `just doctor llm` invokes deep validation: Python imports, GPU/driver, executable/CUDA DLL loading, full model SHA-256 and version-2 pack header. Full hash validation reads all 13.4 GiB and can take several minutes on a slower drive. This is readiness validation; a successful API generation separately proves inference.

`just test-basalt` explicitly exercises the GPU: validates artifacts, starts a temporary server on the configured loopback port, checks health/model discovery, requests a short reply, saves the response and logs, then stops its own process tree. It refuses an occupied port. Startup is limited to two minutes and the generation request to ten minutes, allowing for a cold model read from a slower drive. This is separate from the offline `just test` suite.

Install reruns verify the cached release and compare every managed release file before copying missing files. Changed release files cause an actionable failure rather than overwriting edits. Interrupted extraction can be rerun. curl resumes release partial downloads; a checksum failure preserves invalid bytes separately. Model downloads reuse the existing bounded HTTP range downloader and retain partial bytes across retries; reruns validate and skip complete artifacts.

- Missing runtime or DLLs: `just install basalt`. A driver supporting CUDA 13 is still required; the CUDA version printed by nvidia-smi alone does not prove runtime DLL availability.
- Missing/truncated/corrupt pack: `just models basalt`, then `just validate basalt`.
- Port occupied: stop the conflicting server or change `settings.server.port` in `config/tools.yaml`.
- Out of memory: close other GPU applications and reduce `max-context` in the manifest. For RAM expert models, Windows commit/pagefile capacity also matters. This adapter makes no registry, pagefile or TDR changes.
- Wrong GPU: this x64 build requires sm_120; older NVIDIA GPUs cannot serve as its primary GPU.

Updates are explicit: review and change the release version/path, URL, size/digest, Python requirements/lock and compatible model pin together. Normal bootstrap does not float to latest. Existing version directories and user work are preserved.

Upstream Windows builds have less GPU quality/performance validation than Linux. Fresh-Windows reconstruction and inference on other hardware remain separate checks. Do not apply RTX 5090 benchmark numbers to this workstation.

## Workstation validation

On 2026-12-10, the pinned release/environment and starter pack passed runtime imports, executable/CUDA loading, model SHA-256/header verification, offline repository tests and an unchanged install rerun. The live test on this Windows x64 workstation (RTX 5070 Ti 16 GB, driver 610.62, Ryzen 7 3700X, 64 GB RAM) passed health, model discovery and chat completion: “Hello! How can I help you today?” The engine reported 11.5 GiB of weights on the GPU and 1.9 GiB in RAM; cold loading took about 155 seconds. The ten-token reply is a functionality check, not a throughput benchmark. The test stopped its process tree and released the GPU memory afterward. Port 18080 was selected because another application occupies 8080.

Local evidence is retained under `logs/basalt-smoke-ee4d8a5f38fa480280f50f5621ec09ee.*` and `cache/basalt/home/.cache/basalt/2c42e60b297fe760/engine.log`. These ignored machine artifacts are not part of the reproducible specification. A fresh-Windows reconstruction remains unverified.

## Sources

Verified against the [v0.7.2 release](https://github.com/jesdga95/basalt/releases/tag/v0.7.2), [platform requirements](https://github.com/jesdga95/basalt/blob/v0.7.2/docs/platforms.md), [Gemma memory table](https://github.com/jesdga95/basalt/blob/v0.7.2/docs/models/gemma4.md), [configuration](https://github.com/jesdga95/basalt/blob/v0.7.2/docs/configuration/index.md), and [official pack repository](https://huggingface.co/jesdga/Gemma-4-Basalt).

Qwen3.6-35B-A3B was deliberately not selected: this Basalt adapter keeps its entire 21.1 GiB of weights on one GPU, exceeding 16 GB VRAM despite other model architectures supporting RAM experts.
