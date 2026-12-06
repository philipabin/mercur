FROM oven/bun:1 AS builder
WORKDIR /app

# Copy root manifests and all workspace package.json files
COPY package.json bun.lock ./
COPY apps/api/package.json ./apps/api/
COPY packages/core/package.json ./packages/core/
COPY packages/types/package.json ./packages/types/
COPY packages/cli/package.json ./packages/cli/
COPY packages/client/package.json ./packages/client/
COPY packages/dashboard-sdk/package.json ./packages/dashboard-sdk/
COPY packages/dashboard-shared/package.json ./packages/dashboard-shared/
COPY packages/admin/package.json ./packages/admin/
COPY packages/vendor/package.json ./packages/vendor/
COPY packages/plugins/stripe-connector/package.json ./packages/plugins/stripe-connector/

RUN bun install --frozen-lockfile

# Copy full source and build
COPY . .
RUN bun run --filter @mercurjs/core build && bun run --filter @acme/api build

FROM oven/bun:1 AS runner
WORKDIR /app
ENV NODE_ENV=production

COPY --from=builder /app/package.json ./
COPY --from=builder /app/bun.lock ./
COPY --from=builder /app/node_modules ./node_modules
COPY --from=builder /app/apps/api ./apps/api
COPY --from=builder /app/packages ./packages

WORKDIR /app/apps/api
EXPOSE 9000
CMD ["bun", "run", "start"]
