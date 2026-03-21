FROM python:3.11-slim-bookworm

# Install Node.js, npm, and nginx (no redis-server — use external Redis)
RUN apt-get update && apt-get install -y \
    nodejs \
    npm \
    nginx \
    curl \
    && rm -rf /var/lib/apt/lists/*

# Create a working directory
WORKDIR /app

# Set environment variables
ENV APP_DATA_DIRECTORY=/app/user_data
ENV TEMP_DIRECTORY=/tmp/presenton
ENV PUPPETEER_CACHE_DIR=/app/.cache/puppeteer
ENV FASTAPI_PORT=8000
ENV NEXTJS_PORT=3000

# Ollama is expected as an external service (set OLLAMA_HOST env var)
# No local ollama installation needed

# Install dependencies for FastAPI
COPY servers/fastapi/requirements.txt ./
RUN pip install -r requirements.txt

# Install dependencies for Next.js
WORKDIR /app/servers/nextjs
COPY servers/nextjs/package.json servers/nextjs/package-lock.json ./
RUN npm install

# Install chrome for puppeteer
RUN npx puppeteer browsers install chrome --install-deps

# Copy Next.js app
COPY servers/nextjs/ /app/servers/nextjs/

# Build the Next.js app
WORKDIR /app/servers/nextjs
RUN npm run build

WORKDIR /app

# Copy FastAPI and start script
COPY servers/fastapi/ ./servers/fastapi/
COPY start.js LICENSE NOTICE ./

# Copy nginx configuration template (envsubst resolves port variables at startup)
COPY nginx.conf /etc/nginx/nginx.conf.template

# Create non-root user (UID 1001, GID 0 — OpenShift convention)
# OpenShift runs containers with an arbitrary UID but always GID 0
RUN groupadd -g 1001 appuser || true && \
    useradd -u 1001 -g 0 -m -d /home/appuser -s /bin/bash appuser

# Set permissions for all writable directories
# GID 0 with g+rwx is the OpenShift convention for arbitrary UID support
RUN mkdir -p /app/user_data /tmp/presenton /app/.cache && \
    chown -R 1001:0 /app && \
    chmod -R g+rwx /app && \
    chown -R 1001:0 /tmp/presenton && \
    chmod -R g+rwx /tmp/presenton && \
    # Nginx directories need to be writable by non-root
    chown -R 1001:0 /var/lib/nginx /var/log/nginx /etc/nginx && \
    chmod -R g+rwx /var/lib/nginx /var/log/nginx /etc/nginx && \
    # Puppeteer cache
    chown -R 1001:0 /app/.cache && \
    chmod -R g+rwx /app/.cache

# Expose non-privileged port
EXPOSE 8080

# Switch to non-root user
USER 1001

# Start nginx and application servers (no system service commands)
# Resolve port variables in nginx config template, then start servers
CMD ["/bin/bash", "-c", "envsubst '${FASTAPI_PORT} ${NEXTJS_PORT}' < /etc/nginx/nginx.conf.template > /etc/nginx/nginx.conf && nginx -g 'daemon on;' && node /app/start.js"]
