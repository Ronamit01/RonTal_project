FROM ubuntu:noble

ENV DEBIAN_FRONTEND=noninteractive
ENV TZ=Asia/Jerusalem

RUN apt-get update && apt-get install -y \
    tzdata \
    curl \
    jq \
    ca-certificates \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

COPY bin/ /app/bin/
COPY data/ /app/data/

RUN chmod +x /app/bin/*.sh

CMD ["bash", "-c", "./bin/collect.sh && ./bin/normalise.sh && ./bin/analyse.sh"]
