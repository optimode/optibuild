#!/bin/bash
# tag.sh - Tag phase functions for OptiBuild

# Tag a specific platform image with an additional tag
tag_platform_image() {
    local source_tag="$1"
    local target_tag="$2"
    local platform_suffix="$3"

    local source_ref
    local target_ref
    source_ref=$(get_private_image_ref "$IMAGE_NAME" "${source_tag}-${platform_suffix}")
    target_ref=$(get_private_image_ref "$IMAGE_NAME" "${target_tag}-${platform_suffix}")

    log_debug "Tagging: $source_ref -> $target_ref"

    # Use crane to tag (this is instant, no data transfer)
    if ! crane tag "$source_ref" "${target_tag}-${platform_suffix}"; then
        die "Failed to tag: $source_ref -> $target_ref"
    fi

    log_debug "Tagged: $target_ref"
}

# Verify that base version tags exist before tagging
verify_base_images() {
    log_info "Verifying base version images exist..."

    local platforms=()

    # Check which platforms we need to verify
    platforms+=("$(get_platform_suffix "$LOCAL_PLATFORM")")
    if [[ -n "$REMOTE_BUILDER" ]]; then
        platforms+=("$(get_platform_suffix "$REMOTE_PLATFORM")")
    fi

    for platform_suffix in "${platforms[@]}"; do
        local image_ref
        image_ref=$(get_private_image_ref "$IMAGE_NAME" "${VERSION}-${platform_suffix}")

        log_debug "Checking: $image_ref"

        if ! validate_image_exists "$image_ref"; then
            die "Base image not found: $image_ref (run build phase first)"
        fi

        log_debug "Found: $image_ref"
    done

    log_success "All base version images verified"
}

# Main tag phase function
tag_phase() {
    log_info "=== TAG PHASE ==="

    # Verify base images exist
    verify_base_images

    # If no additional tags, nothing to do
    if [[ ${#TAGS[@]} -eq 0 ]]; then
        log_info "No additional tags configured, skipping tag phase"
        return 0
    fi

    # Determine which platforms to tag
    local platforms=()
    platforms+=("$(get_platform_suffix "$LOCAL_PLATFORM")")
    if [[ -n "$REMOTE_BUILDER" ]]; then
        platforms+=("$(get_platform_suffix "$REMOTE_PLATFORM")")
    fi

    # Tag each additional tag for each platform
    for tag in "${TAGS[@]}"; do
        log_info "Applying tag: $tag"

        for platform_suffix in "${platforms[@]}"; do
            tag_platform_image "$VERSION" "$tag" "$platform_suffix"
        done

        log_success "Tag applied: $tag"
    done

    log_success "Tag phase completed successfully"
}
