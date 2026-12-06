# syntax=docker/dockerfile:1

FROM oven/bun:1 AS base
WORKDIR /app

# 1. Install dependencies with hoisted linker so workspace & Medusa packages resolve cleanly
FROM base AS deps
COPY package.json bun.lock* bun.lockb* ./
COPY packages ./packages
COPY apps ./apps

RUN printf '[install]\nlinker = "hoisted"\n' > bunfig.toml \
 && bun -e ' \
  const fs = require("fs"); \
  const p = "packages/cli/package.json"; \
  const pkg = JSON.parse(fs.readFileSync(p, "utf8")); \
  const root = JSON.parse(fs.readFileSync("package.json", "utf8")); \
  const ver = (root.dependencies && root.dependencies["@medusajs/medusa"]) || (root.devDependencies && root.devDependencies["@medusajs/medusa"]) || "*"; \
  pkg.dependencies = pkg.dependencies || {}; \
  if (!pkg.dependencies["@medusajs/medusa"] && !(pkg.devDependencies && pkg.devDependencies["@medusajs/medusa"])) { \
    pkg.dependencies["@medusajs/medusa"] = ver; \
    fs.writeFileSync(p, JSON.stringify(pkg, null, 2) + "\n"); \
  } \
' \
 && (bun install --frozen-lockfile || bun install)

# 2. Build workspace packages in dependency order
FROM base AS builder
COPY . .
COPY --from=deps /app/bunfig.toml ./bunfig.toml
COPY --from=deps /app/node_modules ./node_modules
COPY --from=deps /app/packages/cli/package.json ./packages/cli/package.json

RUN bun run --filter @mercurjs/types build \
 && bun run --filter @mercurjs/dashboard-sdk build \
 && bun run --filter @mercurjs/cli build \
 && mkdir -p packages/core/node_modules/@mercurjs \
 && ln -sfn /app/packages/cli packages/core/node_modules/@mercurjs/cli \
 && bun run --filter @mercurjs/core build \
 && bun run --filter @acme/api build

# 3. Production runtime stage
FROM oven/bun:1 AS runner
WORKDIR /app
ENV NODE_ENV=production

COPY --from=builder /app/package.json ./
COPY --from=builder /app/bunfig.toml ./
COPY --from=builder /app/node_modules ./node_modules
COPY --from=builder /app/packages ./packages
COPY --from=builder /app/apps/api ./apps/api

EXPOSE 9000
CMD ["bun", "run", "--filter", "@acme/api", "start"]
