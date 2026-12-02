FROM node:24-alpine
WORKDIR /home/node/app/rems-directory

COPY --chown=node:node . .
RUN apk upgrade --no-cache zlib && npm install --global npm@11.21.2 && npm install
EXPOSE 3323

HEALTHCHECK --interval=30s --start-period=15s --timeout=10m --retries=10 CMD wget --no-verbose --tries=1 --spider http://127.0.0.1:${SERVER_PORT:-3323}/health || exit 1
CMD npm run dev
