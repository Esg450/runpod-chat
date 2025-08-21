#!/usr/bin/env bash
set -euo pipefail

APP_HOME=${APP_HOME:-/opt/text-generation-webui}
WORKSPACE=${WORKSPACE:-/workspace}
VENV_PATH=${VENV_PATH:-/opt/venv}
PORT=${PORT:-7860}
API_PORT=${API_PORT:-5000}
WEBUI_FLAGS=${WEBUI_FLAGS:-"--listen --listen-host 0.0.0.0 --listen-port ${PORT} --api --api-port ${API_PORT}"}
TORCH_INDEX_URL=${TORCH_INDEX_URL:-"https://download.pytorch.org/whl/cu128"}

# Ensure workspace subdirs exist and persist user_data + models there
mkdir -p "${WORKSPACE}/user_data" "${WORKSPACE}/models"
if [ ! -e "${APP_HOME}" ]; then mkdir -p "${APP_HOME}"; fi

# Clone or update to latest main
if [ ! -d "${APP_HOME}/.git" ]; then
  git clone --depth=1 https://github.com/oobabooga/text-generation-webui.git "${APP_HOME}"
else
  git -C "${APP_HOME}" fetch --depth=1 origin main && git -C "${APP_HOME}" reset --hard origin/main
fi

# Symlink persistent paths
mkdir -p "${APP_HOME}/user_data"
if [ ! -L "${APP_HOME}/user_data" ]; then
  rm -rf "${APP_HOME}/user_data" && ln -s "${WORKSPACE}/user_data" "${APP_HOME}/user_data"
fi
mkdir -p "${APP_HOME}/user_data/models"
if [ ! -L "${APP_HOME}/user_data/models" ]; then
  rm -rf "${APP_HOME}/user_data/models" && ln -s "${WORKSPACE}/models" "${APP_HOME}/user_data/models"
fi

# Python deps: Torch first (per upstream instructions), then WebUI requirements
source "${VENV_PATH}/bin/activate"
python -V
pip install --upgrade pip

# Install PyTorch matching CUDA 12.8 wheels (upstream lists this family)
pip install --index-url "${TORCH_INDEX_URL}" "torch==2.7.1"  # see WebUI README for up-to-date torch lines
# Install WebUI deps (NVIDIA/AVX2 defaults). Switch file if needed.
pip install -r "${APP_HOME}/requirements.txt" --upgrade

# Optional: install extension requirements via the update wizard if you set INSTALL_EXTENSIONS=TRUE
if [[ "${INSTALL_EXTENSIONS:-false}" == "true" ]]; then
  echo "Installing extension requirements..."
  bash -lc "cd '${APP_HOME}' && LAUNCH_AFTER_INSTALL=FALSE ./update_wizard_linux.sh --install-extensions-reqs || true"
fi

# Persist default flags (can also be provided via WEBUI_FLAGS)
mkdir -p "${APP_HOME}/user_data"
echo "${WEBUI_FLAGS}" > "${APP_HOME}/user_data/CMD_FLAGS.txt"

# Auth (optional): set GRADIO_AUTH="user:pass" as env var to gate the UI
EXTRA_FLAGS=()
if [[ -n "${GRADIO_AUTH:-}" ]]; then
  EXTRA_FLAGS+=(--gradio-auth "${GRADIO_AUTH}")
fi
if [[ -n "${SUBPATH:-}" ]]; then
  EXTRA_FLAGS+=(--subpath "${SUBPATH}")
fi
if [[ "${NOWEBUI:-false}" == "true" ]]; then
  EXTRA_FLAGS+=(--nowebui)
fi

cd "${APP_HOME}"
echo "Starting Text Generation WebUI on 0.0.0.0:${PORT} (API ${API_PORT})"
exec python server.py ${WEBUI_FLAGS} "${EXTRA_FLAGS[@]}"

