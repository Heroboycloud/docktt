# ---------- Build stage ----------
FROM node:lts-alpine AS build

RUN apk add --no-cache zstd tar \
    && corepack enable pnpm

WORKDIR /src

# Copy the entire context (safe — no "not found" possible), then prune.
COPY . .

RUN pnpm install --frozen-lockfile \
    && pnpm build \
    && cd lib \
    && npm pack --pack-destination /tmp

# ---------- Runtime stage ----------
FROM node:lts-alpine AS runtime

RUN apk add --no-cache zstd \
    && corepack enable \
    && rm -rf /opt/yarn* /usr/local/lib/node_modules/yarn

COPY --from=build /tmp/coderaft-*.tgz /tmp/coderaft.tgz

RUN mkdir -p /usr/local/lib/node_modules/coderaft \
    && tar -xzf /tmp/coderaft.tgz -C /usr/local/lib/node_modules/coderaft --strip-components=1 \
    && ln -s ../lib/node_modules/coderaft/dist/cli.mjs /usr/local/bin/coderaft \
    && rm /tmp/coderaft.tgz \
    && zstd -9 --rm /usr/local/bin/node -o /usr/local/bin/node.zst \
    && printf '%s\n' \
       '#!/bin/sh' \
       'set -e' \
       'if [ -f /usr/local/bin/node.zst ] && [ ! -x /usr/local/bin/node ]; then' \
       '  zstd -qd /usr/local/bin/node.zst -o /tmp/.node' \
       '  mv /tmp/.node /usr/local/bin/node' \
       '  chmod +x /usr/local/bin/node' \
       '  rm -f /usr/local/bin/node.zst' \
       'fi' \
       'exec /usr/local/bin/node "$@"' \
       > /usr/local/bin/node \
    && chmod +x /usr/local/bin/node

# ---------- Final stage ----------
FROM alpine:3.22

RUN apk add --no-cache bash zstd libstdc++ \
    && mkdir -p /data/workspace /data/home \
    && ln -s /data/home /root \
    && echo '{"type":"module"}' > /data/workspace/package.json \
    && printf 'import { createServer } from "node:http";\n\nconst server = createServer((req, res) => {\n  res.writeHead(200, { "Content-Type": "text/plain" });\n  res.end("Hello from CodeRaft!\\n");\n});\n\nserver.listen(3000, () => {\n  console.log("Server running at http://localhost:3000");\n});\n' > /data/workspace/index.ts

COPY --from=runtime /usr/local/ /usr/local/

VOLUME /data
EXPOSE 6063
CMD ["coderaft", "/data/workspace"]
