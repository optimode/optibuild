# Sample Project

This is a sample project demonstrating how to use OptiBuild.

## Contents

- `build.conf` - Configuration file with all available options documented
- `Dockerfile` - Simple example Dockerfile using build arguments

## Usage

### 1. Copy Configuration Template

Copy `build.conf` to your own project and customize:

```bash
cp build.conf /path/to/your/project/
```

### 2. Edit Configuration

Edit the configuration to match your project:

```bash
# Required fields
PROJECT_PATH="."
VERSION="1.0.0"
IMAGE_NAME="your-app-name"

# Optional: Add remote builder for cross-platform builds
REMOTE_BUILDER="amd64-builder"

# Optional: Add tags
TAGS=(
    "latest"
    "1.0"
)

# Optional: Add build arguments
BUILD_ARGS=(
    "NODE_VERSION=20"
)

# Deployment settings
GITHUB_ORG="your-org"
DOCKERHUB_ORG="your-org"
```

### 3. Run Build

From your project directory:

```bash
# Using relative path (if optibuild is in parent directory)
../../optibuild all

# Using absolute path
/path/to/optibuild/optibuild all

# Or add optibuild to your PATH
export PATH="/path/to/optibuild:$PATH"
optibuild all
```

## Testing This Sample

To test this sample project directly:

```bash
cd examples/sample-project

# Edit build.conf first - at minimum update:
# - GITHUB_ORG (if deploying to GitHub)
# - DOCKERHUB_ORG (if deploying to Docker Hub)
# - REMOTE_BUILDER (if you have a remote builder configured)

# Run build (without deploy to test locally)
../../optibuild build tag manifest

# Check results in private registry
crane ls registry.optimode.net/sample-app

# If everything looks good, deploy
../../optibuild deploy
```

## What Gets Built

With the default configuration, the framework will create:

**Platform-specific images:**
- `registry.optimode.net/sample-app:1.0.5-amd64`
- `registry.optimode.net/sample-app:1.0.5-arm64`
- `registry.optimode.net/sample-app:latest-amd64`
- `registry.optimode.net/sample-app:latest-arm64`
- `registry.optimode.net/sample-app:1.0-amd64`
- `registry.optimode.net/sample-app:1.0-arm64`
- `registry.optimode.net/sample-app:1-amd64`
- `registry.optimode.net/sample-app:1-arm64`

**Multiplatform manifests:**
- `registry.optimode.net/sample-app:1.0.5` (points to both platforms)
- `registry.optimode.net/sample-app:latest` (points to both platforms)
- `registry.optimode.net/sample-app:1.0` (points to both platforms)
- `registry.optimode.net/sample-app:1` (points to both platforms)

And if deployment is enabled, the same structure in:
- `ghcr.io/your-org/sample-app:*`
- `docker.io/your-org/sample-app:*`

## Customization Ideas

1. **Change base image**: Modify Dockerfile to use different base (Python, PHP, etc.)
2. **Add real application**: Replace dummy content with actual application code
3. **Adjust build args**: Add custom build arguments for your application
4. **Change tagging scheme**: Modify TAGS array to match your versioning strategy
5. **Local-only builds**: Leave REMOTE_BUILDER empty to only build for local platform

## Next Steps

1. Create your own `build.conf` based on this example
2. Run `optibuild build` to test the build phase
3. Run `optibuild build tag manifest` to test without deploying
4. When ready, run `optibuild all` to build and deploy
