# syntax=docker/dockerfile:1
FROM oven/bun:1 AS base
WORKDIR /app

# 1. Install dependencies (keeps root + workspace node_modules intact)
FROM base AS deps
COPY package.json bun.lock* bun.lockb* ./
COPY packages ./packages
COPY apps ./apps

RUN bun install --frozen-lockfile

# 2. Build directly on top of deps so workspace node_modules are preserved
FROM deps AS builder
COPY . .

RUN bun run --filter @mercurjs/types build \
 && bun run --filter @mercurjs/dashboard-sdk build \
 && bun run --filter @mercurjs/cli build \
 && bun run --filter @mercurjs/core build \
 && bun run --filter @acme/api build

# 3. Production runtime
FROM base AS runner
ENV NODE_ENV=production
WORKDIR /app

COPY --from=builder /app/package.json ./
COPY --from=builder /app/node_modules ./node_modules
COPY --from=builder /app/packages ./packages
COPY --from=builder /app/apps/api ./apps/api

WORKDIR /app/apps/api
EXPOSE 9000
CMD ["bun", "run", "start"]
