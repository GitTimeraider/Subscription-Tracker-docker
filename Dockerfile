# Build stage
FROM python:3.15-slim as builder

WORKDIR /app

# Install build dependencies
RUN apt-get update \
	&& apt-get install -y --no-install-recommends \
		build-essential \
		default-libmysqlclient-dev \
		libpq-dev \
		pkg-config \
		gcc \
		python3-dev \
	&& rm -rf /var/lib/apt/lists/*

# Install Python dependencies
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Runtime stage
FROM python:3.15-slim

WORKDIR /app

# Install runtime dependencies only.
# apt-get upgrade pulls in Debian security fixes that are newer than the base image.
# Privilege dropping uses setpriv (util-linux, already in the base image) instead of gosu.
RUN apt-get update \
	&& apt-get upgrade -y \
	&& apt-get install -y --no-install-recommends \
		default-mysql-client \
		libpq5 \
		curl \
	&& rm -rf /var/lib/apt/lists/*

# Create application user and group at build time for security hardening
# This supports read-only filesystems and user: directives
RUN groupadd -r -g 1000 appgroup \
	&& useradd -r -u 1000 -g appgroup -m -s /bin/bash appuser \
	&& mkdir -p /app/instance \
	&& chown -R appuser:appgroup /app

# Copy installed packages from builder stage (version-agnostic)
COPY --from=builder /usr/local/lib/ /usr/local/lib/
COPY --from=builder /usr/local/bin /usr/local/bin

# Copy application files and set ownership
COPY --chown=appuser:appgroup . .

# Make entrypoint executable
RUN chmod +x /app/docker-entrypoint.sh

# Create writable directories for read-only filesystem compatibility
RUN mkdir -p /tmp/app-runtime /var/tmp/app /app/instance \
	&& chown -R appuser:appgroup /tmp/app-runtime /var/tmp/app /app/instance \
	&& chmod 755 /tmp/app-runtime /var/tmp/app \
	&& chmod 775 /app/instance

ENV FLASK_APP=run.py \
	USER=appuser \
	GROUP=appgroup \
	UID=1000 \
	GID=1000

# Health check configuration
HEALTHCHECK --interval=5m --timeout=10s --start-period=40s --retries=3 \
	CMD curl -f -s -o /dev/null http://localhost:5000/health || exit 1

EXPOSE 5000

ENTRYPOINT ["/app/docker-entrypoint.sh"]
CMD ["gunicorn", "-c", "gunicorn.conf.py", "run:app"]
