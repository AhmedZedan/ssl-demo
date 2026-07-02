FROM node:18-alpine

WORKDIR /app

# Copy the app file
COPY index.js .

# Expose the internal port (not published — nginx proxies to this)
EXPOSE 3000

CMD ["node", "index.js"]
