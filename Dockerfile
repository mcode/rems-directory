FROM node:24.24.0-alpine3.25 AS build
WORKDIR /home/node/app/rems-directory

COPY package.json package-lock.json tsconfig.json ./
COPY src/ ./src/
RUN --mount=type=secret,id=alpine_ca,target=/etc/ssl/certs/ca-certificates.crt \
    export NODE_EXTRA_CA_CERTS=/etc/ssl/certs/ca-certificates.crt \
    && npm ci --no-audit \
    && ./node_modules/.bin/tsc \
    && npm prune --omit=dev --no-audit

FROM node:24.24.0-alpine3.25 AS runtime-files
# Retain the installed account data when removing the shell-dependent layout.
RUN --network=none apk add --no-network alpine-baselayout-data \
    && rm -rf /usr/local/lib/node_modules /usr/local/bin/npm /usr/local/bin/npx \
        /usr/local/bin/yarn /usr/local/bin/yarnpkg /opt/yarn-* \
        /usr/local/bin/docker-entrypoint.sh \
    && apk del --no-network alpine-baselayout busybox busybox-binsh ssl_client \
    && node -e "const fs = require('node:fs'); fs.mkdirSync('/tmp', { recursive: true }); fs.chmodSync('/tmp', 0o1777)"

# Copy the resulting filesystem so the removed tools are absent from all shipped layers.
FROM scratch
COPY --from=runtime-files / /
WORKDIR /home/node/app/rems-directory
COPY --from=build --chown=node:node /home/node/app/rems-directory/dist/ ./dist/
COPY --from=build --chown=node:node /home/node/app/rems-directory/node_modules/ ./node_modules/
COPY --chown=node:node .env ./
COPY --chown=node:node src/spl/ ./src/spl/

EXPOSE 3323
HEALTHCHECK --interval=30s --start-period=15s --timeout=10m --retries=10 \
    CMD ["node", "-e", "require('node:http').get('http://127.0.0.1:' + (process.env.SERVER_PORT || '3323') + '/health', response => { response.resume(); process.exitCode = response.statusCode === 200 ? 0 : 1; }).on('error', () => { process.exitCode = 1; });"]
CMD ["node", "./dist/server.js"]
