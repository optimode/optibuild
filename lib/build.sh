#!/bin/bash
# build.sh - Build phase functions for OptiBuild

# Build image for a specific platform
build_for_platform() {
    local platform="$1"
    local builder="$2"

    local platform_suffix
    platform_suffix=$(get_platform_suffix "$platform")

    local image_tag="${VERSION}-${platform_suffix}"
    local image_ref
    image_ref=$(get_private_image_ref "$IMAGE_NAME" "$image_tag")

    log_info "Building for $platform (tag: $image_tag)"

    # Prepare build command
    local build_cmd=(
        docker buildx build
        --platform "$platform"
        --network host
        --file "${PROJECT_PATH}/${DOCKERFILE}"
        --tag "$image_ref"
        --push
    )

    # Add builder if specified
    if [[ -n "$builder" ]]; then
        build_cmd+=(--builder "$builder")
        log_debug "Using builder: $builder"
    fi

    # Add build arguments
    for arg in "${BUILD_ARGS[@]}"; do
        build_cmd+=(--build-arg "$arg")
        log_debug "Build arg: $arg"
    done

    # Add cache settings (use private registry for cache)
    local cache_ref
    cache_ref=$(get_private_image_ref "$IMAGE_NAME" "buildcache-${platform_suffix}")
    build_cmd+=(
        --cache-from "type=registry,ref=${cache_ref}"
        --cache-to "type=registry,ref=${cache_ref},mode=max"
    )

    # Set build context
    local build_context="${PROJECT_PATH}/${BUILD_CONTEXT}"
    build_cmd+=("$build_context")

    # Log command in verbose mode
    if [[ "$VERBOSE" == "true" ]]; then
        log_debug "Build command: ${build_cmd[*]}"
    fi

    # Execute build
    log_info "Executing build for $platform..."
    if ! "${build_cmd[@]}"; then
        die "Build failed for platform: $platform"
    fi

    log_success "Build completed for $platform: $image_ref"
}

# Main build phase function
build_phase() {
    log_info "=== BUILD PHASE ==="

    # Build for local platform
    log_info "Building for local platform: $LOCAL_PLATFORM"
    build_for_platform "$LOCAL_PLATFORM" "$LOCAL_BUILDER"

    # Build for remote platform if remote builder is configured
    if [[ -n "$REMOTE_BUILDER" ]]; then
        log_info "Building for remote platform: $REMOTE_PLATFORM"
        build_for_platform "$REMOTE_PLATFORM" "$REMOTE_BUILDER"
    else
        log_info "Remote builder not configured, skipping $REMOTE_PLATFORM build"
    fi

    log_success "Build phase completed successfully"
}
