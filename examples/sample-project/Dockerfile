# Sample Dockerfile for OptiBuild example
#
# This is a simple example showing how build arguments work
# and demonstrating a multi-stage build.

# Accept build arguments
ARG NODE_VERSION=20
ARG APP_ENV=production

# Build stage
FROM node:${NODE_VERSION}-alpine AS builder

WORKDIR /app

# In a real project, you would copy package files and install dependencies
# COPY package*.json ./
# RUN npm ci --only=production

# Copy application files
# COPY . .

# Runtime stage
FROM node:${NODE_VERSION}-alpine

WORKDIR /app

# Copy from builder
# COPY --from=builder /app /app

# Set environment
ENV NODE_ENV=${APP_ENV}

# Create a simple test file to verify the build
RUN echo "Sample application built successfully" > /app/README.txt && \
    echo "Node version: ${NODE_VERSION}" >> /app/README.txt && \
    echo "Environment: ${APP_ENV}" >> /app/README.txt && \
    echo "Build date: $(date -u +'%Y-%m-%d %H:%M:%S UTC')" >> /app/README.txt

# Default command
CMD ["cat", "/app/README.txt"]

# Labels
LABEL org.opencontainers.image.title="Sample Application"
LABEL org.opencontainers.image.description="Example image for OptiBuild"
LABEL org.opencontainers.image.vendor="Optimode"
