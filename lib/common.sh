#!/bin/bash
# common.sh - Shared utilities for OptiBuild

# Color codes for logging
COLOR_RESET='\033[0m'
COLOR_RED='\033[0;31m'
COLOR_GREEN='\033[0;32m'
COLOR_BLUE='\033[0;34m'
COLOR_GRAY='\033[0;90m'

# Global verbose flag (set by main script)
VERBOSE=${VERBOSE:-false}

#
# Logging functions
#

log_info() {
    echo -e "${COLOR_BLUE}[INFO]${COLOR_RESET} $*" >&2
}

log_success() {
    echo -e "${COLOR_GREEN}[SUCCESS]${COLOR_RESET} $*" >&2
}

log_error() {
    echo -e "${COLOR_RED}[ERROR]${COLOR_RESET} $*" >&2
}

log_debug() {
    if [[ "$VERBOSE" == "true" ]]; then
        echo -e "${COLOR_GRAY}[DEBUG]${COLOR_RESET} $*" >&2
    fi
}

#
# Error handling
#

die() {
    log_error "$@"
    exit 1
}

require_cmd() {
    local cmd="$1"
    if ! command -v "$cmd" &>/dev/null; then
        die "Required command not found: $cmd"
    fi
}

#
# Platform helpers
#

# Extract platform suffix (amd64|arm64) from platform string
# Input: linux/amd64 or linux/arm64
# Output: amd64 or arm64
get_platform_suffix() {
    local platform="$1"
    case "$platform" in
        linux/amd64) echo "amd64" ;;
        linux/arm64) echo "arm64" ;;
        *) die "Unsupported platform: $platform" ;;
    esac
}

# Detect local platform from uname
detect_local_platform() {
    local arch
    arch=$(uname -m)
    case "$arch" in
        aarch64|arm64) echo "linux/arm64" ;;
        x86_64|amd64)  echo "linux/amd64" ;;
        *)             die "Unsupported architecture: $arch" ;;
    esac
}

# Detect remote platform (opposite of local)
detect_remote_platform() {
    local local_platform="$1"
    case "$local_platform" in
        linux/arm64) echo "linux/amd64" ;;
        linux/amd64) echo "linux/arm64" ;;
        *)           die "Cannot determine remote platform for: $local_platform" ;;
    esac
}

#
# Image reference helpers
#

# Build full private registry image reference
# Args: image_name, tag
get_private_image_ref() {
    local image_name="$1"
    local tag="$2"
    echo "${PRIVATE_REGISTRY}/${image_name}:${tag}"
}

# Build full public registry image reference
# Args: registry_type (github|dockerhub), image_name, tag
get_public_image_ref() {
    local registry_type="$1"
    local image_name="$2"
    local tag="$3"

    case "$registry_type" in
        github)
            #echo "ghcr.io/${GITHUB_ORG}/${image_name}:${tag}"
            echo "ghcr.io/${image_name}:${tag}"
            ;;
        dockerhub)
            #echo "docker.io/${DOCKERHUB_ORG}/${image_name}:${tag}"
            echo "docker.io/${image_name}:${tag}"
            ;;
        *)
            die "Unknown registry type: $registry_type"
            ;;
    esac
}

#
# Validation functions
#

# Validate version format (basic semver check)
validate_version() {
    local version="$1"
    if [[ ! "$version" =~ ^[0-9]+\.[0-9]+(\.[0-9]+)?(-[a-zA-Z0-9]+)?$ ]]; then
        die "Invalid version format: $version (expected semver-like format)"
    fi
}

# Check if image:tag exists in registry using crane
validate_image_exists() {
    local image_ref="$1"
    log_debug "Checking if image exists: $image_ref"

    if ! crane manifest "$image_ref" &>/dev/null; then
        return 1
    fi
    return 0
}

# Check dependencies at startup
check_dependencies() {
    log_debug "Checking dependencies..."
    require_cmd docker
    require_cmd crane

    # Check if docker buildx is available
    if ! docker buildx version &>/dev/null; then
        die "docker buildx not found. Please install buildx support."
    fi

    log_debug "All dependencies satisfied"
}
