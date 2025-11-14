#!/bin/bash
# manifest.sh - Manifest creation functions for OptiBuild

# Create a multiplatform manifest for a specific tag
create_manifest() {
    local tag="$1"

    local manifest_ref
    manifest_ref=$(get_private_image_ref "$IMAGE_NAME" "$tag")

    log_info "Creating manifest for tag: $tag"

    # Determine which platforms to include in manifest
    local platforms=()
    platforms+=("$(get_platform_suffix "$LOCAL_PLATFORM")")
    if [[ -n "$REMOTE_BUILDER" ]]; then
        platforms+=("$(get_platform_suffix "$REMOTE_PLATFORM")")
    fi

    # Build list of platform-specific image references
    local platform_refs=()
    for platform_suffix in "${platforms[@]}"; do
        local platform_ref
        platform_ref=$(get_private_image_ref "$IMAGE_NAME" "${tag}-${platform_suffix}")

        # Verify the platform image exists
        if ! validate_image_exists "$platform_ref"; then
            die "Platform image not found: $platform_ref (run build and tag phases first)"
        fi

        platform_refs+=("$platform_ref")
        log_debug "Including in manifest: $platform_ref"
    done

    # Create manifest using crane index append
    # crane index append creates a manifest list that points to the platform-specific images
    log_debug "Creating manifest: $manifest_ref"

    # Use crane to create manifest
    # crane index append -m <ref> -m <ref> ... -t <manifest>
    local crane_cmd=(crane index append)
    for ref in "${platform_refs[@]}"; do
        crane_cmd+=(-m "$ref")
    done
    crane_cmd+=(-t "$manifest_ref")

    if ! "${crane_cmd[@]}"; then
        die "Failed to create manifest: $manifest_ref"
    fi

    log_success "Manifest created: $manifest_ref"
}

# Main manifest phase function
manifest_phase() {
    log_info "=== MANIFEST PHASE ==="

    # Create manifest for the version tag
    create_manifest "$VERSION"

    # Create manifests for additional tags
    for tag in "${TAGS[@]}"; do
        create_manifest "$tag"
    done

    log_success "Manifest phase completed successfully"
}
