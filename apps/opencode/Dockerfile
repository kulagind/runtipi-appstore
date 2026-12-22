FROM debian:bookworm-slim

# OpenCode version to install (from https://opencode.ai/v2/install).
# Override at build time: docker build --build-arg OPENCODE_VERSION=x.y.z -t opencode-v2:x.y.z .
ARG OPENCODE_VERSION=2.6.7

RUN apt-get update \
 && apt-get install -y --no-install-recommends curl ca-certificates git jq openssh-client \
 && rm -rf /var/lib/apt/lists/* \
 && curl -fsSL https://opencode.ai/v2/install | bash -s -- --version "${OPENCODE_VERSION}"

# mise bootstrap run by the app template's entrypoint (see docker-compose.json)
COPY mise-init.sh /usr/local/bin/mise-init.sh

ENV PATH="/root/.opencode/bin:${PATH}"
WORKDIR /workspace
ENTRYPOINT ["opencode"]
