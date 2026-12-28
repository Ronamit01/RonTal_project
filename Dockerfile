FROM ubuntu:noble

ENV TZ=Asia/Jerusalem
ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y \
    python3 \
    curl \
    jq \
    ca-certificates \
    tzdata \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

COPY *.sh /app/
COPY data/ /app/data/

RUN chmod +x /app/*.sh

CMD ["bash", "-c", "./collect.sh && ./normalise.sh && ./analyse.sh"]
