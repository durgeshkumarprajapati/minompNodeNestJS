# ==============================================================================
# STAGE 1: BUILD STAGE
# ==============================================================================

# Use official Node.js 22 Alpine image as the base image for compilation.
# - RATIONALE: Alpine Linux is highly optimized for size, reducing deployment latency.
# - SECURITY: Smaller base image has a significantly smaller attack surface (fewer binaries).
# - PERFORMANCE: Alpine's base image layers are small, meaning faster download and startup times.
# - SIZE: Base size is ~40MB compared to ~350MB for standard Debian-based images.
FROM node:22-alpine AS builder

# Set the working directory inside the container for stage 1.
# - RATIONALE: Separates container filesystem operations from system root folders.
# - SECURITY: Confines build steps to a standard directory (/app).
# - PERFORMANCE: Grouping files in a single root folder simplifies caching and copy commands.
# - SIZE: No impact on image size.
WORKDIR /app

# Copy dependency definition files (package.json and yarn.lock) to the work directory.
# - RATIONALE: Required to install dependencies. Copying these first allows Docker to cache the installation layer.
# - SECURITY: Copies only package configurations, preventing source exposure at this step.
# - PERFORMANCE: Docker layer caching is preserved. If package.json/yarn.lock don't change, dependencies are not reinstalled.
# - SIZE: Minimal impact (under 300KB).
COPY package.json yarn.lock ./

# Install ALL dependencies (including devDependencies needed for compiling TypeScript).
# - RATIONALE: Installs TypeScript compiler (tsc), NestJS CLI, and linting tools.
# - SECURITY: Using --frozen-lockfile prevents package versions from shifting, ensuring build reproducibility.
# - PERFORMANCE: Fast install using locked version mapping. Caches node_modules for stage caching.
# - SIZE: Adds devDependencies, but these are discarded in the final production stage.
RUN yarn install --frozen-lockfile

# Copy the configuration and build files.
# - RATIONALE: Required to compile the NestJS project using the Nest CLI and TypeScript.
# - SECURITY: Source code and configs are loaded to compile, but excluded from production stage.
# - PERFORMANCE: Only configuration files are copied, maintaining layer separation.
# - SIZE: Tiny impact (a few kilobytes).
COPY tsconfig.json nest-cli.json ./

# Copy the source code folder.
# - RATIONALE: Imports the source files to prepare for building.
# - SECURITY: Transpiles raw TypeScript into CommonJS JavaScript.
# - PERFORMANCE: Executed after configs are set.
# - SIZE: Adds raw source code files (~10MB), which will be discarded in the next stage.
COPY src/ ./src/

# Transpile TypeScript into production-ready JavaScript code.
# - RATIONALE: Generates JavaScript files inside the /app/dist directory.
# - SECURITY: Compiles the code to JavaScript, removing TypeScript decorators and TS compiler bindings.
# - PERFORMANCE: Build outputs are saved statically, enabling native node execution without ts-node.
# - SIZE: Generates /app/dist containing build outputs (~3MB).
RUN yarn run build

# Install ONLY production dependencies to optimize the size of the final image.
# - RATIONALE: Prunes devDependencies from node_modules.
# - SECURITY: Removes build-only tools (nest CLI, typescript, spec libraries) reducing production dependencies.
# - PERFORMANCE: Re-runs yarn install with --production flags, fetching only package runtime scripts.
# - SIZE: Cuts node_modules size down by up to 70-80% before the files are copied to stage 2.
RUN yarn install --production --frozen-lockfile --prefer-offline


# ==============================================================================
# STAGE 2: PRODUCTION STAGE
# ==============================================================================

# Use Node.js 22 Alpine for the execution environment to align versions and maximize efficiency.
# - RATIONALE: A clean execution container containing no compile-time tools.
# - SECURITY: Eliminates compiler binaries, ensuring code execution is the only function.
# - PERFORMANCE: Minimizes memory overhead, leaving more space for execution cache.
# - SIZE: Kept strictly to runtime essentials (~40MB base).
FROM node:22-alpine AS runner

# Set production environment variables inside the execution environment.
# - RATIONALE: Ensures libraries (like Express, NestJS) optimize internal behaviors (e.g. disable debug logs).
# - SECURITY: Informs NestJS that the system is running in production mode.
# - PERFORMANCE: Express disables view caching bypasses, yielding up to 3x throughput improvement.
# - SIZE: No impact on size.
ENV NODE_ENV=production

# Set the working directory inside the execution container.
# - RATIONALE: Organizes production runtime paths.
# - SECURITY: Confines all application operations to /app.
# - PERFORMANCE: Speeds up lookup for runtime configurations.
# - SIZE: No impact.
WORKDIR /app

# Copy the compiled Javascript files from the build stage.
# - RATIONALE: Transfers only compiled code (dist) to the clean runner container.
# - SECURITY: Prevents raw TypeScript source files from being available on the host filesystem.
# - PERFORMANCE: Fast copy of compiled files.
# - SIZE: Adds only build artifacts (~3-5MB).
COPY --from=builder /app/dist ./dist

# Copy production node_modules from the build stage.
# - RATIONALE: Restores the production dependencies necessary for application runtime.
# - SECURITY: Excludes development dependencies, protecting the container from testing utilities.
# - PERFORMANCE: Copies cached libraries directly without network calls.
# - SIZE: Restores ~100MB of production dependencies, avoiding devDependencies (~400MB).
COPY --from=builder /app/node_modules ./node_modules

# Copy package metadata configurations.
# - RATIONALE: Allows scripts inside package.json to be visible if needed.
# - SECURITY: Kept minimal.
# - PERFORMANCE: No performance impact.
# - SIZE: Negligible (<5KB).
COPY package.json ./

# Change ownership of /app files to the built-in non-root 'node' user.
# - RATIONALE: The Alpine Node image provides a standard 'node' user. We apply correct access rights.
# - SECURITY: Prevents the application from running with root privileges, mitigating container breakout risks.
# - PERFORMANCE: Minor one-time overhead during image creation.
# - SIZE: No impact.
RUN chown -R node:node /app

# Switch context to the non-root 'node' user.
# - RATIONALE: Applies execution safety controls.
# - SECURITY: Critical for production. Any potential command injection will execute as 'node' and cannot modify system files.
# - PERFORMANCE: No overhead.
# - SIZE: No impact.
USER node

# Expose port 3000 to bind connection mappings.
# - RATIONALE: Standard documentation metadata indicating where the application listens.
# - SECURITY: Restricts exposure to designated port bindings.
# - PERFORMANCE: No overhead.
# - SIZE: No impact.
EXPOSE 3000

# Configure a built-in health check to check container liveness.
# - RATIONALE: Notifies orchestration engines (Fargate, Kubernetes, Compose) if the container is healthy.
# - SECURITY: Wget runs locally within container limits, keeping endpoint monitoring internal.
# - PERFORMANCE: Checks every 30 seconds with minimal processor load.
# - SIZE: No impact.
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD wget --no-verbose --tries=1 --spider http://localhost:3000/ || exit 1

# Start the application using node directly.
# - RATIONALE: Runs the app with node as PID 1, ensuring standard signal mapping.
# - SECURITY: Avoids wrapping in shell commands, allowing system signals (SIGTERM/SIGINT) to reach the app directly.
# - PERFORMANCE: Native execution speed, bypassing extra shell shell processes.
# - SIZE: No impact.
CMD ["node", "dist/main.js"]
