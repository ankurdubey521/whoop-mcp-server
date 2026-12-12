# Build stage: compilers for better-sqlite3 and the TypeScript build. None of it ships.
FROM node:24-slim@sha256:0e0ff40c39bc087845bfb27465a0df4ea419520094bc35842ff83dd8cbe6f9b6 AS build

WORKDIR /app

# Install dependencies for better-sqlite3
RUN apt-get update && apt-get install -y python3 make g++ && rm -rf /var/lib/apt/lists/*

# Copy package files (the server's, and the WHOOP client package it's built on)
COPY package*.json ./
COPY packages/whoop-client/package.json ./packages/whoop-client/

# Install dependencies
RUN npm ci

# Copy source files
COPY tsconfig.json ./
COPY packages/whoop-client/tsconfig.json ./packages/whoop-client/
COPY packages/whoop-client/src ./packages/whoop-client/src
COPY src ./src

# Build TypeScript, then drop the development dependencies
RUN npm run build && npm prune --omit=dev

# Runtime stage: the built server and its production dependencies, run as a non-root user.
FROM node:24-slim@sha256:0e0ff40c39bc087845bfb27465a0df4ea419520094bc35842ff83dd8cbe6f9b6

# The MCP Registry checks this label to confirm the image belongs to the server it lists.
LABEL io.modelcontextprotocol.server.name="io.github.yuridivonis/whoop-mcp-server" \
      org.opencontainers.image.source="https://github.com/yuridivonis/whoop-mcp-server" \
      org.opencontainers.image.description="Your WHOOP recovery, sleep, strain and workouts in Claude, ChatGPT or other MCP apps. Self-hosted." \
      org.opencontainers.image.licenses="MIT"

WORKDIR /app

COPY --from=build /app/package.json ./
COPY --from=build /app/node_modules ./node_modules
COPY --from=build /app/dist ./dist
# node_modules links to the WHOOP client package here.
COPY --from=build /app/packages/whoop-client/package.json ./packages/whoop-client/
COPY --from=build /app/packages/whoop-client/dist ./packages/whoop-client/dist

# Data directory for SQLite, owned by the user the server runs as
RUN mkdir -p /data && chown node:node /data

ENV NODE_ENV=production
ENV DB_PATH=/data/whoop.db
ENV MCP_MODE=http
ENV PORT=3000

EXPOSE 3000

USER node

CMD ["node", "dist/index.js"]
