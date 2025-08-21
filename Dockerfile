# syntax=docker/dockerfile:1
FROM nvidia/cuda:12.8.1-cudnn-runtime-ubuntu22.04

ENV DEBIAN_FRONTEND=noninteractive \
    PYTHONUNBUFFERED=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1 \
    VENV_PATH=/opt/venv \
    APP_HOME=/opt/text-generation-webui \
    WORKSPACE=/workspace \
    PORT=7860 \
    API_PORT=5000 \
    WEBUI_FLAGS="--listen --listen-host 0.0.0.0 --listen-port ${PORT} --api --api-port ${API_PORT}" \
    # Torch wheel channel; adjust if you switch GPU vendor
    TORCH_INDEX_URL="https://download.pytorch.org/whl/cu128"

# OS deps
RUN apt-get update && apt-get install -y --no-install-recommends \
      git git-lfs curl ca-certificates tini \
      python3.11 python3.11-venv python3.11-dev \
      build-essential wget unzip \
    && rm -rf /var/lib/apt/lists/* \
    && git lfs install

# App user
RUN useradd -m -u 1000 appuser

# Python venv
RUN python3.11 -m venv ${VENV_PATH} && \
    ${VENV_PATH}/bin/pip install --upgrade pip wheel setuptools

# Prepare dirs
RUN mkdir -p ${APP_HOME} ${WORKSPACE}
RUN chown -R appuser:appuser ${APP_HOME} ${WORKSPACE}

# Bootstrap script that pulls latest on every container start
ADD --chown=appuser:appuser https://raw.githubusercontent.com/oobabooga/text-generation-webui/master/docker/.dockerignore /tmp/.noop || true
USER appuser
WORKDIR /home/appuser

# Copy start script
COPY --chown=appuser:appuser start-webui.sh /usr/local/bin/start-webui.sh
RUN chmod +x /usr/local/bin/start-webui.sh

# Expose WebUI + API
EXPOSE 7860/tcp
EXPOSE 5000/tcp

# Healthcheck (simple port probe on WebUI)
HEALTHCHECK --interval=30s --timeout=5s --start-period=60s --retries=10 CMD bash -lc "exec 3<>/dev/tcp/127.0.0.1/${PORT} && echo -e 'GET / HTTP/1.0\r\n' >&3 || exit 1"

ENTRYPOINT ["/usr/bin/tini","--"]
CMD ["/usr/local/bin/start-webui.sh"]

