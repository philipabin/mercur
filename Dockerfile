# syntax=docker/dockerfile:1

FROM oven/bun:1 AS base
WORKDIR /app

# 1. Install dependencies using all workspace package.json files
FROM base AS deps
COPY . .
RUN find . -not -path '*/.*' -not -name 'package.json' -not -name 'bun.lock' -not -name 'bun.lockb' -type f -delete \
 && find . -type d -empty -delete 2>/dev/null || true
RUN bun install --frozen-lockfile

# 2. Build workspace packages in dependency order
FROM base AS builder
COPY . .
COPY --from=deps /app/node_modules ./node_modules

RUN bun run --filter @mercurjs/cli build \
 && bun run --filter @mercurjs/core build \
 && bun run --filter @acme/api build

# 3. Production runtime stage
FROM oven/bun:1 AS runner
WORKDIR /app
ENV NODE_ENV=production

COPY --from=builder /app/package.json ./
COPY --from=builder /app/node_modules ./node_modules
COPY --from=builder /app/packages ./packages
COPY --from=builder /app/apps/api ./apps/api

EXPOSE 9000
CMD ["bun", "run", "--filter", "@acme/api", "start"]
