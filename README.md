# Moonshot SOP

This folder contains helper scripts for running the `kimi_poc/operator/02_moe` workflow inside a fresh ROCm container.

## Files

- `run.sh`: launches the base container with Podman
- `run_kimi_poc.sh`: end-to-end wrapper that prepares `aiter`, unpacks `kimi_poc-main.zip`, runs `02_moe`, and copies logs back to the host
- `kimi_poc-main.zip`: input package copied into the container

## What `run_kimi_poc.sh` does

The wrapper script performs the following steps:

1. Starts a fresh container from `vllm/vllm-openai-rocm:v0.18.0`
2. Mounts the current host workspace to `/workspace` inside the container
3. Removes any preinstalled `amd-aiter`
4. Clones `https://github.com/ROCm/aiter.git`
5. Checks out branch `dev/a16wi4_a8w4_merge`
6. Installs `aiter` in develop mode
7. Installs `tabulate`
8. Verifies `amd-aiter` and `flydsl`
9. Copies and extracts `kimi_poc-main.zip` into `/app`
10. Enters `/app/kimi_poc/operator/02_moe`
11. Renames any existing `logs` directory with the current timestamp
12. Runs `bash ./run.sh` and redirects its output to a host-side log file
13. Copies the generated `logs` directory back to the host

## Basic usage

Run from this directory:

```bash
cd Moonshot_SOP
./run_kimi_poc.sh
```

## Outputs

Each run creates timestamped host-side artifacts in `Moonshot_SOP`:

- `02_moe_run_<timestamp>.log`
  - full stdout/stderr from `kimi_poc/operator/02_moe/run.sh`
- `logs_<timestamp>/`
  - copied `02_moe/logs` directory from inside the container
- `logs_<timestamp>/moe_2stage_tp_summary_<timestamp>.csv`
  - summary CSV produced by the benchmark

Example:

```text
02_moe_run_20260417_001754.log
logs_20260417_001754/
```

## Useful environment variables

You can override these when launching the script:

- `WORKSPACE_DIR`
  - host directory mounted to `/workspace`
  - default: the directory containing `run_kimi_poc.sh`
- `KIMI_ZIP`
  - path to the zip package copied into the container
  - default: `./kimi_poc-main.zip`
- `CONTAINER_NAME`
  - Podman container name
  - default: `kimi_vllm_aiter`
- `RUN_TIMESTAMP`
  - timestamp used in output file names
  - default: current time in `YYYYMMDD_HHMMSS`
- `HOST_RUN_LOG`
  - path for captured `02_moe` stdout/stderr
- `HOST_LOGS_DIR`
  - destination directory for copied benchmark logs
- `KEEP_CONTAINER`
  - set to `1` to keep the container after the script exits
  - default: `0`

Example with custom output names:

```bash
RUN_TIMESTAMP=manual_test \
HOST_RUN_LOG=${PROJECT_DIR}/$/Moonshot_SOP/02_moe_manual.log \
HOST_LOGS_DIR=${PROJECT_DIR}/Moonshot_SOP/logs_manual \
./run_kimi_poc.sh
```

Keep the container for post-run inspection:

```bash
KEEP_CONTAINER=1 ./run_kimi_poc.sh
```
