FROM debian:bookworm-slim

RUN apt-get update \
 && apt-get install -y --no-install-recommends curl ca-certificates git jq openssh-client \
 && rm -rf /var/lib/apt/lists/* \
 && curl -fsSL https://opencode.ai/v2/install | bash

ENV PATH="/root/.opencode/bin:${PATH}"
WORKDIR /workspace
ENTRYPOINT ["opencode"]
