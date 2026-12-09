# Stage 1: Build dependencies in an isolated builder stage
FROM python:3.12-slim AS builder
WORKDIR /build

COPY requirements.txt .
RUN pip install --no-cache-dir --prefix=/install -r requirements.txt

# Stage 2: Minimal hardened runtime image
FROM python:3.12-slim
WORKDIR /app

# Apply latest OS security patches to eliminate base-image CVEs
RUN apt-get update && apt-get upgrade -y --no-install-recommends \
    && rm -rf /var/lib/apt/lists/*

# Create a non-root system user and group
RUN groupadd -r appgroup && useradd -r -g appgroup appuser

# Copy installed Python packages and application code
COPY --from=builder /install /usr/local
COPY main.py .

# Switch to non-root user before starting the server
USER appuser

EXPOSE 8000
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD python -c "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8000/healthz')" || exit 1

CMD ["uvicorn", "main:app", "--host", "0.0.0.0", "--port", "8000"]