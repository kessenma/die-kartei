# syntax=docker/dockerfile:1.6
# web/Dockerfile: the static Die Kartei website (landing page, research posts, privacy).
#
# Build context is the REPOSITORY ROOT:
#   docker build -f web/Dockerfile -t kartei-web .
#   docker run --rm -p 8080:80 kartei-web
#
# Output is plain HTML/CSS/JS served by nginx. There's no Node.js at runtime.

FROM node:24-slim AS builder
WORKDIR /site
COPY web/package.json web/package-lock.json ./
RUN --mount=type=cache,target=/root/.npm npm ci --no-audit --no-fund
# Copy sources explicitly so a local web/node_modules or web/dist never enters the image.
COPY web/astro.config.mjs web/tsconfig.json ./
COPY web/src ./src
COPY web/public ./public
# Shared brand files (app icon, App Store badges, model logos); `npm run build` copies them
# into public/ via ../brand/sync.mjs, which resolves to /brand here.
COPY brand /brand
ENV ASTRO_TELEMETRY_DISABLED=1
RUN npm run build

FROM nginx:stable-alpine AS runner
COPY web/nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=builder /site/dist /usr/share/nginx/html
EXPOSE 80
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD wget -qO /dev/null http://127.0.0.1/ || exit 1
