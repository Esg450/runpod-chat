# syntax=docker/dockerfile:1
FROM nvidia/cuda:12.8.1-cudnn-runtime-ubuntu22.04

ENV DEBIAN_FRONTEND=noninteractive \
    PYTHONUNBUFFERED=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1 \
    VENV_PATH=/opt/venv \
    APP_HOME=/opt/text-generation-webui \
    WORKSPACE=/workspace \
    TORCH_INDEX_URL="https://download.pytorch.org/whl/cu128"

# Set defaults in separate ENV lines to avoid expansion warnings
ENV PORT=7860
ENV API_PORT=5000
# Do NOT assemble WEBUI_FLAGS here; we’ll do it in start-webui.sh

RUN apt-get update && apt-get install -y --no-install-recommends \
      git git-lfs curl ca-certificates tini \
      python3.11 python3.11-venv python3.11-dev \
      build-essential wget unzip \
    && rm -rf /var/lib/apt/lists/* \
    && git lfs install

RUN useradd -m -u 1000 appuser

RUN python3.11 -m venv ${VENV_PATH} && \
    ${VENV_PATH}/bin/pip install --upgrade pip wheel setuptools

RUN mkdir -p ${APP_HOME} ${WORKSPACE} && \
    chown -R appuser:appuser ${APP_HOME} ${WORKSPACE}

USER appuser
WORKDIR /home/appuser

COPY --chown=appuser:appuser start-webui.sh /usr/local/bin/start-webui.sh
RUN chmod +x /usr/local/bin/start-webui.sh

EXPOSE 7860/tcp
EXPOSE 5000/tcp

HEALTHCHECK --interval=30s --timeout=5s --start-period=60s --retries=10 \
  CMD bash -lc "exec 3<>/dev/tcp/127.0.0.1/${PORT} && echo -e 'GET / HTTP/1.0\r\n' >&3 || exit 1"

ENTRYPOINT ["/usr/bin/tini","--"]
CMD ["/usr/local/bin/start-webui.sh"]
