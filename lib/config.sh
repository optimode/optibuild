#!/bin/bash
# config.sh - Configuration loading and validation for OptiBuild

# Default configuration values
DEFAULT_DOCKERFILE="Dockerfile"
DEFAULT_BUILD_CONTEXT="."
DEFAULT_LOCAL_BUILDER=""
DEFAULT_DEPLOY_TO_GITHUB=true
DEFAULT_DEPLOY_TO_DOCKERHUB=true

# Load configuration from file
load_config() {
    local config_file="$1"

    if [[ ! -f "$config_file" ]]; then
        die "Configuration file not found: $config_file"
    fi

    log_debug "Loading configuration from: $config_file"

    # Source the configuration file
    # shellcheck disable=SC1090
    source "$config_file" || die "Failed to load configuration file: $config_file"

    log_debug "Configuration loaded successfully"
}

# Validate required configuration fields
validate_config() {
    log_debug "Validating configuration..."

    # Required fields
    [[ -z "$PROJECT_PATH" ]] && die "PROJECT_PATH is required in configuration"
    [[ -z "$VERSION" ]] && die "VERSION is required in configuration"
    [[ -z "$IMAGE_NAME" ]] && die "IMAGE_NAME is required in configuration"
    [[ -z "$PRIVATE_REGISTRY" ]] && die "PRIVATE_REGISTRY is required in configuration"

    # Validate version format
    validate_version "$VERSION"

    # Validate project path exists
    if [[ ! -d "$PROJECT_PATH" ]]; then
        die "PROJECT_PATH does not exist: $PROJECT_PATH"
    fi

    # Apply defaults for optional fields
    DOCKERFILE="${DOCKERFILE:-$DEFAULT_DOCKERFILE}"
    BUILD_CONTEXT="${BUILD_CONTEXT:-$DEFAULT_BUILD_CONTEXT}"
    LOCAL_BUILDER="${LOCAL_BUILDER:-$DEFAULT_LOCAL_BUILDER}"
    DEPLOY_TO_GITHUB="${DEPLOY_TO_GITHUB:-$DEFAULT_DEPLOY_TO_GITHUB}"
    DEPLOY_TO_DOCKERHUB="${DEPLOY_TO_DOCKERHUB:-$DEFAULT_DEPLOY_TO_DOCKERHUB}"

    # Validate Dockerfile exists
    local dockerfile_path="${PROJECT_PATH}/${DOCKERFILE}"
    if [[ ! -f "$dockerfile_path" ]]; then
        die "Dockerfile not found: $dockerfile_path"
    fi

    # Auto-detect platforms if not configured
    if [[ -z "$LOCAL_PLATFORM" ]]; then
        LOCAL_PLATFORM=$(detect_local_platform)
        log_debug "Auto-detected local platform: $LOCAL_PLATFORM"
    fi

    if [[ -z "$REMOTE_PLATFORM" ]]; then
        REMOTE_PLATFORM=$(detect_remote_platform "$LOCAL_PLATFORM")
        log_debug "Auto-detected remote platform: $REMOTE_PLATFORM"
    fi

    # Initialize empty arrays if not set
    TAGS=("${TAGS[@]}")
    BUILD_ARGS=("${BUILD_ARGS[@]}")

    # Validate deploy settings
    if [[ "$DEPLOY_TO_GITHUB" == "true" && -z "$GITHUB_ORG" ]]; then
        die "GITHUB_ORG is required when DEPLOY_TO_GITHUB=true"
    fi

    if [[ "$DEPLOY_TO_DOCKERHUB" == "true" && -z "$DOCKERHUB_ORG" ]]; then
        die "DOCKERHUB_ORG is required when DEPLOY_TO_DOCKERHUB=true"
    fi

    log_debug "Configuration validation complete"
}

# Display current configuration (for debugging)
show_config() {
    log_info "Configuration summary:"
    echo "  Project: $PROJECT_PATH"
    echo "  Image: $IMAGE_NAME"
    echo "  Version: $VERSION"
    echo "  Private registry: $PRIVATE_REGISTRY"
    echo "  Local platform: $LOCAL_PLATFORM"
    echo "  Remote platform: $REMOTE_PLATFORM"
    if [[ -n "$LOCAL_BUILDER" ]]; then
        echo "  Local builder: $LOCAL_BUILDER"
    else
        echo "  Local builder: (system default)"
    fi
    if [[ -n "$REMOTE_BUILDER" ]]; then
        echo "  Remote builder: $REMOTE_BUILDER"
    else
        echo "  Remote builder: (not configured - local builds only)"
    fi
    if [[ ${#TAGS[@]} -gt 0 ]]; then
        echo "  Additional tags: ${TAGS[*]}"
    fi
    if [[ ${#BUILD_ARGS[@]} -gt 0 ]]; then
        echo "  Build args: ${BUILD_ARGS[*]}"
    fi
    if [[ "$DEPLOY_TO_GITHUB" == "true" ]]; then
        echo "  Deploy to GitHub: ghcr.io/$GITHUB_ORG"
    fi
    if [[ "$DEPLOY_TO_DOCKERHUB" == "true" ]]; then
        echo "  Deploy to Docker Hub: docker.io/$DOCKERHUB_ORG"
    fi
}
