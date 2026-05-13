FROM python:3.12-slim

ARG DOGRAH_REF=main

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

RUN apt-get update \
  && apt-get install -y --no-install-recommends git ca-certificates \
  && rm -rf /var/lib/apt/lists/*

# Clone Dograh source (SDK + examples live in the repo)
RUN git clone --depth 1 --branch "${DOGRAH_REF}" https://github.com/dograh-hq/dograh.git /opt/dograh

# Install SDK plus the example helper dependency used by the bundled scripts.
# Python SDK lives in /sdk/python (the repo also contains a TS SDK in /sdk/typescript)
RUN pip install --no-cache-dir -e /opt/dograh/sdk/python python-dotenv

WORKDIR /opt/dograh

# Keep container alive; you can exec into it and run examples against DOGRAH_API_BASE
CMD ["sleep", "infinity"]
