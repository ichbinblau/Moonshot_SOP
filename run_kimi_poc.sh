#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORKSPACE_DIR="${WORKSPACE_DIR:-${SCRIPT_DIR}}"
LAUNCH_SCRIPT="${SCRIPT_DIR}/run.sh"
KIMI_ZIP="${KIMI_ZIP:-${SCRIPT_DIR}/kimi_poc-main.zip}"
CONTAINER_NAME="${CONTAINER_NAME:-kimi_vllm_aiter}"
RUN_TIMESTAMP="${RUN_TIMESTAMP:-$(date +%Y%m%d_%H%M%S)}"
HOST_LOGS_DIR="${HOST_LOGS_DIR:-${WORKSPACE_DIR}/logs_${RUN_TIMESTAMP}}"
HOST_RUN_LOG="${HOST_RUN_LOG:-${WORKSPACE_DIR}/02_moe_run_${RUN_TIMESTAMP}.log}"
KEEP_CONTAINER="${KEEP_CONTAINER:-1}"

if [[ ! -f "${LAUNCH_SCRIPT}" ]]; then
    echo "Missing container launcher: ${LAUNCH_SCRIPT}" >&2
    exit 1
fi

if [[ ! -f "${KIMI_ZIP}" ]]; then
    echo "Missing package zip: ${KIMI_ZIP}" >&2
    exit 1
fi

cleanup() {
    if [[ "${KEEP_CONTAINER}" == "1" ]]; then
        echo "Keeping container ${CONTAINER_NAME}..."
        return
    fi

    podman rm -f "${CONTAINER_NAME}" >/dev/null 2>&1 || true
}

if podman container exists "${CONTAINER_NAME}"; then
    echo "Removing existing container ${CONTAINER_NAME}..."
    podman rm -f "${CONTAINER_NAME}" >/dev/null
fi

trap cleanup EXIT

echo "Starting container ${CONTAINER_NAME}..."
DETACH=1 RM_CONTAINER=0 WORKSPACE_DIR="${WORKSPACE_DIR}" \
    "${LAUNCH_SCRIPT}" -lc "trap 'exit 0' TERM INT; while :; do sleep 3600; done" >/dev/null

echo "Copying kimi package into /app..."
podman cp "${KIMI_ZIP}" "${CONTAINER_NAME}:/app/"

echo "Preparing aiter and running kimi_poc/operator/02_moe..."
echo "Capturing 02_moe output to ${HOST_RUN_LOG}..."
podman exec -i -e RUN_TIMESTAMP="${RUN_TIMESTAMP}" -e RUN_LOG="/workspace/$(basename "${HOST_RUN_LOG}")" "${CONTAINER_NAME}" bash <<'EOF'
set -Eeuo pipefail

cd /app
python3 -m pip uninstall -y amd-aiter || true

rm -rf /app/aiter
git clone --recursive https://github.com/ROCm/aiter.git
cd /app/aiter
git checkout dev/a16wi4_a8w4_merge
python3 setup.py develop
python3 -m pip install tabulate

python3 -m pip list | grep -E '^amd-aiter[[:space:]]'
python3 -m pip list | grep -E '^flydsl[[:space:]]'

rm -rf /app/kimi_poc /app/kimi_poc-main
if command -v unzip >/dev/null 2>&1; then
    unzip -oq /app/kimi_poc-main.zip -d /app/
else
    python3 - <<'PY'
import zipfile

with zipfile.ZipFile("/app/kimi_poc-main.zip") as zf:
    zf.extractall("/app")
PY
fi

if [[ -d /app/kimi_poc-main && ! -e /app/kimi_poc ]]; then
    mv /app/kimi_poc-main /app/kimi_poc
fi

if [[ ! -d /app/kimi_poc/operator/02_moe ]]; then
    echo "Expected /app/kimi_poc/operator/02_moe after unzip." >&2
    exit 1
fi

cd /app/kimi_poc/operator/02_moe

if [[ -d logs ]]; then
    mv logs "logs_${RUN_TIMESTAMP}"
fi

echo "Writing 02_moe output to ${RUN_LOG}"
bash ./run.sh &> "${RUN_LOG}"
EOF

echo "Copying logs to ${HOST_LOGS_DIR}..."
podman cp "${CONTAINER_NAME}:/app/kimi_poc/operator/02_moe/logs" "${HOST_LOGS_DIR}"

echo "Logs copied to ${HOST_LOGS_DIR}"
