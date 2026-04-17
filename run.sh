#!/usr/bin/env bash
set -Eeuo pipefail

CONTAINER_NAME="${CONTAINER_NAME:-kimi_vllm_aiter}"
IMAGE_NAME="${IMAGE_NAME:-vllm/vllm-openai-rocm:v0.18.0}"
WORKSPACE_DIR="${WORKSPACE_DIR:-$PWD}"
DETACH="${DETACH:-0}"
RM_CONTAINER="${RM_CONTAINER:-1}"
ENTRYPOINT_BIN="${ENTRYPOINT_BIN:-bash}"

run_args=()
if [[ "${DETACH}" == "1" ]]; then
    run_args+=(-d)
else
    run_args+=(-it)
fi

if [[ "${RM_CONTAINER}" == "1" ]]; then
    run_args+=(--rm)
fi

podman run "${run_args[@]}" \
        --device /dev/dri \
        --device /dev/kfd \
        --device=/dev/infiniBand \
        --network host \
        --ipc host \
        --group-add video \
        --cap-add SYS_PTRACE \
        --security-opt seccomp=unconfined \
        --privileged \
        -v "${WORKSPACE_DIR}:/workspace" \
        --name "${CONTAINER_NAME}" \
        --entrypoint "${ENTRYPOINT_BIN}" \
        "${IMAGE_NAME}" \
        "$@"
