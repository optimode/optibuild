#!/bin/bash
# deploy.sh - Deploy phase functions for OptiBuild

# Check if already logged in to a registry
is_logged_in() {
    local registry="$1"

    log_debug "Checking if logged in to $registry..."

    # Try to get auth info from docker config
    if docker system info 2>/dev/null | grep -q "Username"; then
        # Check if we can access the registry with crane
        if crane catalog "$registry" &>/dev/null 2>&1; then
            log_debug "Already authenticated to $registry"
            return 0
        fi
    fi

    return 1
}

# Login to GitHub Container Registry
login_github() {
    local registry="ghcr.io"

    # Check if already logged in
    if is_logged_in "$registry"; then
        log_debug "Already logged in to GitHub Container Registry"
        return 0
    fi

    log_info "Authenticating to GitHub Container Registry..."

    # Try to get token from multiple sources (in order of priority)
    local token=""

    # 1. Environment variable
    if [[ -n "${GITHUB_TOKEN:-}" ]]; then
        token="$GITHUB_TOKEN"
        log_debug "Using GITHUB_TOKEN from environment"
    elif [[ -n "${GITHUB_CR_PAT:-}" ]]; then
        token="$GITHUB_CR_PAT"
        log_debug "Using GITHUB_CR_PAT from environment"
    # 2. Framework config file
    elif [[ -f "${HOME}/.optibuild/config" ]]; then
        # shellcheck disable=SC1091
        source "${HOME}/.optibuild/config"
        if [[ -n "${GITHUB_TOKEN:-}" ]]; then
            token="$GITHUB_TOKEN"
            log_debug "Using GITHUB_TOKEN from framework config"
        elif [[ -n "${GITHUB_CR_PAT:-}" ]]; then
            token="$GITHUB_CR_PAT"
            log_debug "Using GITHUB_CR_PAT from framework config"
        fi
    fi

    # 3. Check if GITHUB_TOKEN is defined in build.conf (already sourced)
    if [[ -z "$token" && -n "${GITHUB_TOKEN:-}" ]]; then
        token="$GITHUB_TOKEN"
        log_debug "Using GITHUB_TOKEN from build.conf"
    elif [[ -z "$token" && -n "${GITHUB_CR_PAT:-}" ]]; then
        token="$GITHUB_CR_PAT"
        log_debug "Using GITHUB_CR_PAT from build.conf"
    fi

    if [[ -z "$token" ]]; then
        die "GitHub token not found. Set GITHUB_TOKEN or GITHUB_CR_PAT in environment, ~/.optibuild/config, or build.conf"
    fi

    # Login using the token
    if ! echo "$token" | docker login ghcr.io -u "$GITHUB_ORG" --password-stdin 2>/dev/null; then
        die "Failed to login to GitHub Container Registry"
    fi

    log_success "Authenticated to GitHub Container Registry"
}

# Login to Docker Hub
login_dockerhub() {
    local registry="docker.io"

    # Check if already logged in
    if is_logged_in "$registry"; then
        log_debug "Already logged in to Docker Hub"
        return 0
    fi

    log_info "Authenticating to Docker Hub..."

    # Try to get credentials from multiple sources (in order of priority)
    local username=""
    local token=""

    # 1. Environment variables
    if [[ -n "${DOCKERHUB_USERNAME:-}" ]]; then
        username="$DOCKERHUB_USERNAME"
        log_debug "Using DOCKERHUB_USERNAME from environment"
    fi

    if [[ -n "${DOCKERHUB_TOKEN:-}" ]]; then
        token="$DOCKERHUB_TOKEN"
        log_debug "Using DOCKERHUB_TOKEN from environment"
    elif [[ -n "${DOCKERHUB_PASSWORD:-}" ]]; then
        token="$DOCKERHUB_PASSWORD"
        log_debug "Using DOCKERHUB_PASSWORD from environment"
    fi

    # 2. Framework config file
    if [[ -f "${HOME}/.optibuild/config" ]]; then
        # shellcheck disable=SC1091
        source "${HOME}/.optibuild/config"

        if [[ -z "$username" && -n "${DOCKERHUB_USERNAME:-}" ]]; then
            username="$DOCKERHUB_USERNAME"
            log_debug "Using DOCKERHUB_USERNAME from framework config"
        fi

        if [[ -z "$token" && -n "${DOCKERHUB_TOKEN:-}" ]]; then
            token="$DOCKERHUB_TOKEN"
            log_debug "Using DOCKERHUB_TOKEN from framework config"
        elif [[ -z "$token" && -n "${DOCKERHUB_PASSWORD:-}" ]]; then
            token="$DOCKERHUB_PASSWORD"
            log_debug "Using DOCKERHUB_PASSWORD from framework config"
        fi
    fi

    # 3. Check build.conf (already sourced)
    if [[ -z "$username" && -n "${DOCKERHUB_USERNAME:-}" ]]; then
        username="$DOCKERHUB_USERNAME"
        log_debug "Using DOCKERHUB_USERNAME from build.conf"
    fi

    if [[ -z "$token" && -n "${DOCKERHUB_TOKEN:-}" ]]; then
        token="$DOCKERHUB_TOKEN"
        log_debug "Using DOCKERHUB_TOKEN from build.conf"
    elif [[ -z "$token" && -n "${DOCKERHUB_PASSWORD:-}" ]]; then
        token="$DOCKERHUB_PASSWORD"
        log_debug "Using DOCKERHUB_PASSWORD from build.conf"
    fi

    # Use DOCKERHUB_ORG as fallback username if not specified
    if [[ -z "$username" ]]; then
        username="$DOCKERHUB_ORG"
        log_debug "Using DOCKERHUB_ORG as username: $username"
    fi

    if [[ -z "$token" ]]; then
        die "Docker Hub token not found. Set DOCKERHUB_TOKEN/DOCKERHUB_PASSWORD in environment, ~/.optibuild/config, or build.conf"
    fi

    # Login using the credentials
    if ! echo "$token" | docker login docker.io -u "$username" --password-stdin 2>/dev/null; then
        die "Failed to login to Docker Hub"
    fi

    log_success "Authenticated to Docker Hub"
}

# Copy a single image from private to public registry
copy_image() {
    local source_ref="$1"
    local target_ref="$2"

    log_debug "Copying: $source_ref -> $target_ref"

    # Use crane copy for efficient transfer
    if ! crane copy "$source_ref" "$target_ref"; then
        die "Failed to copy: $source_ref -> $target_ref"
    fi

    log_debug "Copied: $target_ref"
}

# Deploy all images to a specific registry
deploy_to_registry() {
    local registry_type="$1"  # "github" or "dockerhub"

    log_info "Deploying to $registry_type..."

    # Authenticate to the registry
    case "$registry_type" in
        github)
            login_github
            ;;
        dockerhub)
            login_dockerhub
            ;;
        *)
            die "Unknown registry type: $registry_type"
            ;;
    esac

    # Determine which platforms to deploy
    local platforms=()
    platforms+=("$(get_platform_suffix "$LOCAL_PLATFORM")")
    if [[ -n "$REMOTE_BUILDER" ]]; then
        platforms+=("$(get_platform_suffix "$REMOTE_PLATFORM")")
    fi

    # Build list of all tags to deploy (VERSION + TAGS)
    local all_tags=("$VERSION")
    all_tags+=("${TAGS[@]}")

    # Deploy platform-specific images for each tag
    for tag in "${all_tags[@]}"; do
        for platform_suffix in "${platforms[@]}"; do
            local platform_tag="${tag}-${platform_suffix}"
            local source_ref
            local target_ref
            source_ref=$(get_private_image_ref "$IMAGE_NAME" "$platform_tag")
            target_ref=$(get_public_image_ref "$registry_type" "$IMAGE_NAME" "$platform_tag")

            log_info "Copying platform image: $platform_tag"
            copy_image "$source_ref" "$target_ref"
        done
    done

    # Deploy manifests for each tag
    for tag in "${all_tags[@]}"; do
        local source_ref
        local target_ref
        source_ref=$(get_private_image_ref "$IMAGE_NAME" "$tag")
        target_ref=$(get_public_image_ref "$registry_type" "$IMAGE_NAME" "$tag")

        log_info "Copying manifest: $tag"
        copy_image "$source_ref" "$target_ref"
    done

    log_success "Deployment to $registry_type completed"
}

# Main deploy phase function
deploy_phase() {
    log_info "=== DEPLOY PHASE ==="

    local deployed=false

    # Deploy to GitHub if enabled
    if [[ "$DEPLOY_TO_GITHUB" == "true" ]]; then
        deploy_to_registry "github"
        deployed=true
    else
        log_info "GitHub deployment disabled"
    fi

    # Deploy to Docker Hub if enabled
    if [[ "$DEPLOY_TO_DOCKERHUB" == "true" ]]; then
        deploy_to_registry "dockerhub"
        deployed=true
    else
        log_info "Docker Hub deployment disabled"
    fi

    if [[ "$deployed" == "false" ]]; then
        log_info "No deployment targets enabled"
    else
        log_success "Deploy phase completed successfully"
    fi
}
