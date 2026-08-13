FROM node:20-alpine

WORKDIR /app
COPY package*.json ./
RUN npm install --omit=dev --no-audit --no-fund

COPY app.js ./

# Ejecutar como usuario no-root (uid 1000 = node, viene en la imagen oficial)
RUN chown -R node:node /app
USER node

ENV PORT=3000
EXPOSE 3000

CMD ["node", "app.js"]
