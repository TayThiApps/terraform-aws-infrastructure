#!/bin/bash
# =============================================================================
# S3 Versioning Recovery Demo
# =============================================================================
# This script demonstrates S3 versioning, simulated data modification/deletion,
# and recovery of previous versions with integrity verification.
#
# Prerequisites:
# - AWS CLI configured with appropriate permissions
# - S3 bucket with versioning enabled
# - jq installed (brew install jq)
#
# Compatibility:
# - macOS Bash 3.2+
# - Linux Bash 4.0+
#
# Usage:
#   ./s3-versioning-restore.sh <bucket_name> [region]
#
# Example:
#   ./s3-versioning-restore.sh myco-backup-dr-dev-backup-123456789012 us-east-1
# =============================================================================

set -euo pipefail

# -----------------------------------------------------------------------------
# Configuration
# -----------------------------------------------------------------------------

BUCKET_NAME="${1:-}"
REGION="${2:-us-east-1}"
TEMP_DIR=$(mktemp -d)
# Unique run ID: mktemp -d already guarantees a unique directory name per
# execution (e.g. /tmp/tmp.AbCdEfGh), so reuse its random suffix. This avoids
# collisions when two runs start within the same second.
RUN_ID="${TEMP_DIR##*/}"
RUN_ID="${RUN_ID##*.}"
RUN_ID=$(printf '%s' "$RUN_ID" | tr -cd 'A-Za-z0-9')
RUN_ID="${RUN_ID:-$$}"
TEST_PREFIX="dr-test-$(date +%Y%m%d-%H%M%S)-${RUN_ID}"
TEST_KEY="$TEST_PREFIX/test-document.txt"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Track state
DEMO_FAILED=false

# Metrics storage (Bash 3.2 compatible - explicit variables, no eval)
METRIC_v1_content=""
METRIC_v1_checksum=""
METRIC_v1_timestamp=""
METRIC_v1_version_id=""
METRIC_v2_content=""
METRIC_v2_checksum=""
METRIC_v2_timestamp=""
METRIC_v2_version_id=""
METRIC_incident_timestamp=""
METRIC_incident_epoch=""
METRIC_delete_marker_version_id=""
METRIC_recovery_start=""
METRIC_recovery_start_epoch=""
METRIC_recovered_checksum=""
METRIC_recovery_end=""
METRIC_recovery_end_epoch=""
METRIC_verification_result=""
METRIC_restored_current_version_id=""
METRIC_final_verification_time=""
METRIC_final_verification_epoch=""

# -----------------------------------------------------------------------------
# Metrics Functions (no eval)
# -----------------------------------------------------------------------------

record_metric() {
  local name="$1"
  local value="$2"
  case "$name" in
    v1_content) METRIC_v1_content="$value" ;;
    v1_checksum) METRIC_v1_checksum="$value" ;;
    v1_timestamp) METRIC_v1_timestamp="$value" ;;
    v1_version_id) METRIC_v1_version_id="$value" ;;
    v2_content) METRIC_v2_content="$value" ;;
    v2_checksum) METRIC_v2_checksum="$value" ;;
    v2_timestamp) METRIC_v2_timestamp="$value" ;;
    v2_version_id) METRIC_v2_version_id="$value" ;;
    incident_timestamp) METRIC_incident_timestamp="$value" ;;
    incident_epoch) METRIC_incident_epoch="$value" ;;
    delete_marker_version_id) METRIC_delete_marker_version_id="$value" ;;
    recovery_start) METRIC_recovery_start="$value" ;;
    recovery_start_epoch) METRIC_recovery_start_epoch="$value" ;;
    recovered_checksum) METRIC_recovered_checksum="$value" ;;
    recovery_end) METRIC_recovery_end="$value" ;;
    recovery_end_epoch) METRIC_recovery_end_epoch="$value" ;;
    verification_result) METRIC_verification_result="$value" ;;
    restored_current_version_id) METRIC_restored_current_version_id="$value" ;;
    final_verification_time) METRIC_final_verification_time="$value" ;;
    final_verification_epoch) METRIC_final_verification_epoch="$value" ;;
    *) log_warn "Unknown metric: $name" ;;
  esac
  echo "  METRIC: $name = $value"
}

get_metric() {
  local name="$1"
  case "$name" in
    v1_content) echo "$METRIC_v1_content" ;;
    v1_checksum) echo "$METRIC_v1_checksum" ;;
    v1_timestamp) echo "$METRIC_v1_timestamp" ;;
    v1_version_id) echo "$METRIC_v1_version_id" ;;
    v2_content) echo "$METRIC_v2_content" ;;
    v2_checksum) echo "$METRIC_v2_checksum" ;;
    v2_timestamp) echo "$METRIC_v2_timestamp" ;;
    v2_version_id) echo "$METRIC_v2_version_id" ;;
    incident_timestamp) echo "$METRIC_incident_timestamp" ;;
    incident_epoch) echo "$METRIC_incident_epoch" ;;
    delete_marker_version_id) echo "$METRIC_delete_marker_version_id" ;;
    recovery_start) echo "$METRIC_recovery_start" ;;
    recovery_start_epoch) echo "$METRIC_recovery_start_epoch" ;;
    recovered_checksum) echo "$METRIC_recovered_checksum" ;;
    recovery_end) echo "$METRIC_recovery_end" ;;
    recovery_end_epoch) echo "$METRIC_recovery_end_epoch" ;;
    verification_result) echo "$METRIC_verification_result" ;;
    restored_current_version_id) echo "$METRIC_restored_current_version_id" ;;
    final_verification_time) echo "$METRIC_final_verification_time" ;;
    final_verification_epoch) echo "$METRIC_final_verification_epoch" ;;
    *) echo "" ;;
  esac
}

# -----------------------------------------------------------------------------
# Helper Functions
# -----------------------------------------------------------------------------

log_info() {
  echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
  echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
  echo -e "${RED}[ERROR]${NC} $1"
}

timestamp() {
  date -u +%Y-%m-%dT%H:%M:%SZ
}

# Get epoch seconds (macOS compatible)
epoch_seconds() {
  date +%s
}

cleanup_temp() {
  rm -rf "$TEMP_DIR"
}

trap cleanup_temp EXIT

# Calculate SHA256 checksum of a string (macOS compatible)
checksum_string() {
  local content="$1"
  printf '%s' "$content" | shasum -a 256 | cut -d' ' -f1
}

# Calculate SHA256 checksum of a file (macOS compatible)
checksum_file() {
  local file="$1"
  shasum -a 256 "$file" | cut -d' ' -f1
}

# Delete all versions and delete markers with proper pagination
# Uses indexed arrays (Bash 3.2 compatible), no eval
delete_all_versions() {
  local bucket="$1"
  local prefix="$2"

  log_info "Deleting all versions and delete markers for prefix: $prefix"

  local key_marker=""
  local version_marker=""
  local total_deleted=0
  local page_count=0
  local max_pages=100  # Safety limit

  while true; do
    page_count=$((page_count + 1))

    if [ $page_count -gt $max_pages ]; then
      log_error "Reached maximum page limit ($max_pages) - cleanup incomplete"
      return 1
    fi

    # Build AWS CLI arguments as indexed array (Bash 3.2 compatible)
    local -a aws_args
    aws_args=(s3api list-object-versions --bucket "$bucket" --prefix "$prefix" --region "$REGION" --output json --no-paginate)

    if [ -n "$key_marker" ]; then
      aws_args+=(--key-marker "$key_marker")
    fi
    if [ -n "$version_marker" ]; then
      aws_args+=(--version-id-marker "$version_marker")
    fi

    local response
    local aws_exit_code=0
    response=$(aws "${aws_args[@]}" 2>&1) || aws_exit_code=$?

    if [ $aws_exit_code -ne 0 ]; then
      log_error "Failed to list object versions: $response"
      return 1
    fi

    # Extract versions to delete using jq
    local versions_json
    versions_json=$(echo "$response" | jq -c '[.Versions // [] | .[] | {Key: .Key, VersionId: .VersionId}]') || {
      log_error "Failed to parse versions from response"
      return 1
    }

    # Extract delete markers to delete
    local markers_json
    markers_json=$(echo "$response" | jq -c '[.DeleteMarkers // [] | .[] | {Key: .Key, VersionId: .VersionId}]') || {
      log_error "Failed to parse delete markers from response"
      return 1
    }

    # Combine versions and delete markers
    local objects_json
    objects_json=$(printf '%s\n%s' "$versions_json" "$markers_json" | jq -cs 'add') || {
      log_error "Failed to combine versions and markers"
      return 1
    }

    local count
    count=$(echo "$objects_json" | jq 'length')

    if [ "$count" -gt 0 ]; then
      log_info "Deleting batch of $count objects (page $page_count)..."

      # Create delete request JSON file to avoid command line length issues
      local delete_file="$TEMP_DIR/delete-request-$page_count.json"
      echo "$objects_json" | jq '{Objects: ., Quiet: false}' > "$delete_file"

      # Execute delete with error handling
      local delete_result
      aws_exit_code=0
      delete_result=$(aws s3api delete-objects \
        --bucket "$bucket" \
        --delete "file://$delete_file" \
        --region "$REGION" \
        --output json 2>&1) || aws_exit_code=$?

      rm -f "$delete_file"

      if [ $aws_exit_code -ne 0 ]; then
        log_error "delete-objects command failed: $delete_result"
        return 1
      fi

      # Check for errors in the response
      local error_count
      error_count=$(echo "$delete_result" | jq '[.Errors // [] | .[]] | length' 2>/dev/null) || error_count=0

      if [ "$error_count" -gt 0 ]; then
        log_error "Some objects failed to delete:"
        echo "$delete_result" | jq '.Errors[]' 2>/dev/null
        return 1
      fi

      local deleted_count
      deleted_count=$(echo "$delete_result" | jq '[.Deleted // [] | .[]] | length' 2>/dev/null) || deleted_count=0
      total_deleted=$((total_deleted + deleted_count))
    fi

    # Check for more pages
    local is_truncated
    is_truncated=$(echo "$response" | jq -r '.IsTruncated // false')

    if [ "$is_truncated" = "true" ]; then
      local new_key_marker new_version_marker
      new_key_marker=$(echo "$response" | jq -r '.NextKeyMarker // empty')
      new_version_marker=$(echo "$response" | jq -r '.NextVersionIdMarker // empty')

      # If markers are missing when truncated, return error (no fallback)
      if [ -z "$new_key_marker" ] || [ -z "$new_version_marker" ]; then
        log_error "Pagination markers missing despite IsTruncated=true"
        log_error "NextKeyMarker: '${new_key_marker:-empty}', NextVersionIdMarker: '${new_version_marker:-empty}'"
        return 1
      fi

      key_marker="$new_key_marker"
      version_marker="$new_version_marker"
    else
      # No more pages
      break
    fi
  done

  log_info "Deleted $total_deleted total objects/markers"
  return 0
}

# Verify no objects remain under prefix (paginates through all pages)
verify_cleanup() {
  local bucket="$1"
  local prefix="$2"

  log_info "Verifying cleanup of prefix: $prefix"

  local key_marker=""
  local version_marker=""
  local page_count=0
  local max_pages=100  # Safety limit
  local total_versions=0
  local total_markers=0

  while true; do
    page_count=$((page_count + 1))

    if [ $page_count -gt $max_pages ]; then
      log_error "Reached maximum page limit ($max_pages) during verification"
      return 1
    fi

    # Build AWS CLI arguments as indexed array (Bash 3.2 compatible)
    local -a aws_args
    aws_args=(s3api list-object-versions --bucket "$bucket" --prefix "$prefix" --region "$REGION" --output json --no-paginate)

    if [ -n "$key_marker" ]; then
      aws_args+=(--key-marker "$key_marker")
    fi
    if [ -n "$version_marker" ]; then
      aws_args+=(--version-id-marker "$version_marker")
    fi

    local response
    local aws_exit_code=0
    response=$(aws "${aws_args[@]}" 2>&1) || aws_exit_code=$?

    if [ $aws_exit_code -ne 0 ]; then
      log_error "Failed to verify cleanup: $response"
      return 1
    fi

    local version_count marker_count
    version_count=$(echo "$response" | jq '[.Versions // [] | .[]] | length')
    marker_count=$(echo "$response" | jq '[.DeleteMarkers // [] | .[]] | length')

    total_versions=$((total_versions + version_count))
    total_markers=$((total_markers + marker_count))

    # Check for more pages
    local is_truncated
    is_truncated=$(echo "$response" | jq -r '.IsTruncated // false')

    if [ "$is_truncated" = "true" ]; then
      local new_key_marker new_version_marker
      new_key_marker=$(echo "$response" | jq -r '.NextKeyMarker // empty')
      new_version_marker=$(echo "$response" | jq -r '.NextVersionIdMarker // empty')

      # If markers are missing when truncated, return error
      if [ -z "$new_key_marker" ] || [ -z "$new_version_marker" ]; then
        log_error "Pagination markers missing despite IsTruncated=true during verification"
        return 1
      fi

      key_marker="$new_key_marker"
      version_marker="$new_version_marker"
    else
      # IsTruncated=false - this is the last page
      break
    fi
  done

  if [ "$total_versions" -gt 0 ] || [ "$total_markers" -gt 0 ]; then
    log_error "Cleanup incomplete: $total_versions versions and $total_markers delete markers remain (checked $page_count pages)"
    return 1
  fi

  log_info "Verified: No versions or delete markers remain under prefix (checked $page_count page(s), IsTruncated=false)"
  return 0
}

# Upload object and get version ID directly from put-object response
# Returns ONLY the version ID on stdout
upload_and_get_version() {
  local bucket="$1"
  local key="$2"
  local content="$3"
  local temp_file="$TEMP_DIR/upload-content.txt"

  # Write content to temp file for upload
  printf '%s' "$content" > "$temp_file"

  # Use put-object to get VersionId directly
  local response
  local aws_exit_code=0
  response=$(aws s3api put-object \
    --bucket "$bucket" \
    --key "$key" \
    --body "$temp_file" \
    --region "$REGION" \
    --output json 2>&1) || aws_exit_code=$?

  if [ $aws_exit_code -ne 0 ]; then
    # Write error to stderr, not stdout
    echo "Failed to upload object: $response" >&2
    return 1
  fi

  local version_id
  version_id=$(echo "$response" | jq -r '.VersionId // empty')

  if [ -z "$version_id" ] || [ "$version_id" = "null" ]; then
    echo "No VersionId returned from put-object (is versioning enabled?)" >&2
    return 1
  fi

  # Output ONLY the version ID
  printf '%s' "$version_id"
}

# -----------------------------------------------------------------------------
# Validation
# -----------------------------------------------------------------------------

validate_inputs() {
  if [ -z "$BUCKET_NAME" ]; then
    echo "Usage: $0 <bucket_name> [region]"
    echo ""
    echo "Example:"
    echo "  $0 myco-backup-dr-dev-backup-123456789012 us-east-1"
    exit 1
  fi

  log_info "Validating inputs..."

  # Check required tools
  if ! command -v aws &>/dev/null; then
    log_error "AWS CLI not found"
    exit 1
  fi

  if ! command -v jq &>/dev/null; then
    log_error "jq not found. Install with: brew install jq"
    exit 1
  fi

  # Verify bucket exists and versioning is enabled
  local versioning
  local aws_exit_code=0
  versioning=$(aws s3api get-bucket-versioning \
    --bucket "$BUCKET_NAME" \
    --query 'Status' \
    --output text \
    --region "$REGION" 2>&1) || aws_exit_code=$?

  if [ $aws_exit_code -ne 0 ]; then
    log_error "Failed to check bucket versioning: $versioning"
    exit 1
  fi

  if [ "$versioning" != "Enabled" ]; then
    log_error "Versioning is not enabled on bucket $BUCKET_NAME (status: ${versioning:-None})"
    exit 1
  fi

  log_info "Validation passed - versioning is enabled"
}

# -----------------------------------------------------------------------------
# Test Steps
# -----------------------------------------------------------------------------

step1_create_original() {
  echo ""
  echo "============================================"
  echo "Step 1: Create Original Object (Version 1)"
  echo "============================================"

  local content="Version 1 - Original content created at $(timestamp)"
  local checksum
  checksum=$(checksum_string "$content")

  record_metric "v1_content" "$content"
  record_metric "v1_checksum" "$checksum"
  record_metric "v1_timestamp" "$(timestamp)"

  log_info "Uploading original object..."

  local version_id
  version_id=$(upload_and_get_version "$BUCKET_NAME" "$TEST_KEY" "$content")
  local upload_exit=$?

  if [ $upload_exit -ne 0 ] || [ -z "$version_id" ]; then
    log_error "Failed to upload Version 1"
    DEMO_FAILED=true
    return 1
  fi

  record_metric "v1_version_id" "$version_id"

  log_info "Version 1 created"
  echo "  Version ID: $version_id"
  echo "  Checksum:   $checksum"
  return 0
}

step2_create_updated() {
  echo ""
  echo "============================================"
  echo "Step 2: Overwrite Object (Version 2)"
  echo "============================================"

  sleep 1  # Ensure different timestamp

  local content="Version 2 - Updated content created at $(timestamp)"
  local checksum
  checksum=$(checksum_string "$content")

  record_metric "v2_content" "$content"
  record_metric "v2_checksum" "$checksum"
  record_metric "v2_timestamp" "$(timestamp)"

  log_info "Uploading updated object..."

  local version_id
  version_id=$(upload_and_get_version "$BUCKET_NAME" "$TEST_KEY" "$content")
  local upload_exit=$?

  if [ $upload_exit -ne 0 ] || [ -z "$version_id" ]; then
    log_error "Failed to upload Version 2"
    DEMO_FAILED=true
    return 1
  fi

  record_metric "v2_version_id" "$version_id"

  log_info "Version 2 created (overwrote Version 1)"
  echo "  Version ID: $version_id"
  echo "  Checksum:   $checksum"
  return 0
}

step3_simulate_deletion() {
  echo ""
  echo "============================================"
  echo "Step 3: Simulate Accidental Deletion"
  echo "============================================"

  record_metric "incident_timestamp" "$(timestamp)"
  record_metric "incident_epoch" "$(epoch_seconds)"

  log_warn "Deleting object (simulating accident)..."

  # Use delete-object to get the delete marker version ID
  local response
  local aws_exit_code=0
  response=$(aws s3api delete-object \
    --bucket "$BUCKET_NAME" \
    --key "$TEST_KEY" \
    --region "$REGION" \
    --output json 2>&1) || aws_exit_code=$?

  if [ $aws_exit_code -ne 0 ]; then
    log_error "Failed to delete object: $response"
    DEMO_FAILED=true
    return 1
  fi

  local delete_marker
  delete_marker=$(echo "$response" | jq -r '.DeleteMarker // false')
  local delete_marker_version
  delete_marker_version=$(echo "$response" | jq -r '.VersionId // empty')

  if [ "$delete_marker" = "true" ] && [ -n "$delete_marker_version" ]; then
    log_info "Delete marker created (VersionId: $delete_marker_version)"
    record_metric "delete_marker_version_id" "$delete_marker_version"
  else
    log_error "Expected delete marker was not created"
    log_error "  DeleteMarker flag: $delete_marker"
    log_error "  VersionId: ${delete_marker_version:-empty}"
    log_error "This may indicate versioning is suspended or another issue"
    DEMO_FAILED=true
    return 1
  fi

  # Verify object is not accessible via standard GET
  # Distinguish 404 (expected) from AccessDenied and other errors
  local head_output
  local head_exit=0
  head_output=$(aws s3api head-object \
    --bucket "$BUCKET_NAME" \
    --key "$TEST_KEY" \
    --region "$REGION" 2>&1) || head_exit=$?

  if [ $head_exit -eq 0 ]; then
    log_error "Object is still accessible via HEAD after deletion (unexpected)"
    log_error "Delete marker may not have been applied correctly"
    DEMO_FAILED=true
    return 1
  fi

  # Check for specific error types in the output
  if echo "$head_output" | grep -qi "404\|Not Found\|NoSuchKey"; then
    log_info "Confirmed: Object returns 404 (not accessible via standard GET)"
  elif echo "$head_output" | grep -qi "AccessDenied\|403\|Forbidden"; then
    log_error "HEAD request returned AccessDenied - permission issue, not a valid deletion test"
    log_error "Output: $head_output"
    DEMO_FAILED=true
    return 1
  elif echo "$head_output" | grep -qi "ExpiredToken\|InvalidAccessKeyId\|SignatureDoesNotMatch"; then
    log_error "HEAD request returned authentication error"
    log_error "Output: $head_output"
    DEMO_FAILED=true
    return 1
  else
    # Other non-zero exit - could be network error, etc.
    # Cannot confirm 404 - this is ambiguous, fail the demo
    log_error "HEAD request failed with unrecognized error (exit code: $head_exit)"
    log_error "Output: $head_output"
    log_error "Cannot confirm object deletion - error type unrecognized"
    DEMO_FAILED=true
    return 1
  fi

  return 0
}

step4_list_versions() {
  echo ""
  echo "============================================"
  echo "Step 4: List All Versions"
  echo "============================================"

  log_info "Available versions and delete markers:"

  local response
  local aws_exit_code=0
  response=$(aws s3api list-object-versions \
    --bucket "$BUCKET_NAME" \
    --prefix "$TEST_KEY" \
    --region "$REGION" \
    --output json \
    --no-paginate 2>&1) || aws_exit_code=$?

  if [ $aws_exit_code -ne 0 ]; then
    log_error "Failed to list versions: $response"
    DEMO_FAILED=true
    return 1
  fi

  # Display versions
  echo ""
  echo "Versions:"
  echo "$response" | jq -r '.Versions // [] | .[] | "  \(.VersionId) | \(.LastModified) | IsLatest=\(.IsLatest)"'

  echo ""
  echo "Delete Markers:"
  echo "$response" | jq -r '.DeleteMarkers // [] | .[] | "  \(.VersionId) | \(.LastModified) | IsLatest=\(.IsLatest)"'

  return 0
}

step5_recover_version1() {
  echo ""
  echo "============================================"
  echo "Step 5: Recover Version 1 (Original)"
  echo "============================================"

  record_metric "recovery_start" "$(timestamp)"
  record_metric "recovery_start_epoch" "$(epoch_seconds)"

  local v1_id
  v1_id=$(get_metric "v1_version_id")

  if [ -z "$v1_id" ]; then
    log_error "Version 1 ID not found - cannot recover"
    DEMO_FAILED=true
    return 1
  fi

  local temp_file="$TEMP_DIR/recovered.txt"

  log_info "Downloading Version 1 (ID: $v1_id)..."

  local aws_exit_code=0
  aws s3api get-object \
    --bucket "$BUCKET_NAME" \
    --key "$TEST_KEY" \
    --version-id "$v1_id" \
    "$temp_file" \
    --region "$REGION" >/dev/null 2>&1 || aws_exit_code=$?

  if [ $aws_exit_code -ne 0 ]; then
    log_error "Failed to download Version 1"
    DEMO_FAILED=true
    return 1
  fi

  # Calculate checksum of downloaded file
  local recovered_checksum
  recovered_checksum=$(checksum_file "$temp_file")
  record_metric "recovered_checksum" "$recovered_checksum"

  # Verify downloaded version matches original
  echo ""
  echo "============================================"
  echo "Recovery Verification Results"
  echo "============================================"

  local v1_checksum
  v1_checksum=$(get_metric "v1_checksum")

  echo "Original V1 checksum: $v1_checksum"
  echo "Recovered checksum:   $recovered_checksum"
  echo ""

  if [ "$v1_checksum" = "$recovered_checksum" ]; then
    echo -e "${GREEN}✅ DATA INTEGRITY VERIFIED - Version 1 recovered successfully!${NC}"
    record_metric "verification_result" "SUCCESS"
    # Record recovery_end AFTER verifying checksum of downloaded version
    record_metric "recovery_end" "$(timestamp)"
    record_metric "recovery_end_epoch" "$(epoch_seconds)"
  else
    echo -e "${RED}❌ DATA INTEGRITY FAILED - Checksums do not match!${NC}"
    record_metric "verification_result" "FAILED"
    DEMO_FAILED=true
    return 1
  fi

  echo ""
  echo "Recovered content:"
  echo "---"
  cat "$temp_file"
  echo ""
  echo "---"
  return 0
}

step6_restore_as_current() {
  echo ""
  echo "============================================"
  echo "Step 6: Restore Version 1 as Current"
  echo "============================================"

  local v1_id
  v1_id=$(get_metric "v1_version_id")

  if [ -z "$v1_id" ]; then
    log_error "Version 1 ID not found - cannot restore"
    DEMO_FAILED=true
    return 1
  fi

  log_info "Copying Version 1 as the new current version..."

  local copy_response
  local aws_exit_code=0
  copy_response=$(aws s3api copy-object \
    --bucket "$BUCKET_NAME" \
    --copy-source "$BUCKET_NAME/$TEST_KEY?versionId=$v1_id" \
    --key "$TEST_KEY" \
    --region "$REGION" \
    --output json 2>&1) || aws_exit_code=$?

  if [ $aws_exit_code -ne 0 ]; then
    log_error "Failed to copy Version 1 as current: $copy_response"
    DEMO_FAILED=true
    return 1
  fi

  local new_version_id
  new_version_id=$(echo "$copy_response" | jq -r '.VersionId // empty')

  if [ -n "$new_version_id" ]; then
    log_info "Version 1 restored as current version (new VersionId: $new_version_id)"
    record_metric "restored_current_version_id" "$new_version_id"
  else
    log_info "Version 1 restored as current version"
  fi

  # Verify current version by downloading and checking checksum
  local current_file="$TEMP_DIR/current.txt"
  aws_exit_code=0
  aws s3api get-object \
    --bucket "$BUCKET_NAME" \
    --key "$TEST_KEY" \
    "$current_file" \
    --region "$REGION" >/dev/null 2>&1 || aws_exit_code=$?

  if [ $aws_exit_code -ne 0 ]; then
    log_error "Failed to download current version for verification"
    DEMO_FAILED=true
    return 1
  fi

  local current_checksum
  current_checksum=$(checksum_file "$current_file")
  local current_content
  current_content=$(cat "$current_file")

  echo ""
  echo "Current version after restore:"
  echo "  Content:  $current_content"
  echo "  Checksum: $current_checksum"

  local v1_checksum
  v1_checksum=$(get_metric "v1_checksum")

  if [ "$v1_checksum" = "$current_checksum" ]; then
    echo -e "${GREEN}✅ Current version matches original Version 1${NC}"
    # Record final verification timestamp AFTER confirming checksum match
    record_metric "final_verification_time" "$(timestamp)"
    record_metric "final_verification_epoch" "$(epoch_seconds)"
  else
    echo -e "${RED}❌ Current version does not match original Version 1${NC}"
    DEMO_FAILED=true
    return 1
  fi

  return 0
}

print_summary() {
  echo ""
  echo "============================================"
  echo "RPO/RTO Analysis"
  echo "============================================"
  echo ""
  echo "TIMESTAMPS:"
  echo "  Version 1 created:      $(get_metric 'v1_timestamp')"
  echo "  Version 2 created:      $(get_metric 'v2_timestamp')"
  echo "  Incident occurred:      $(get_metric 'incident_timestamp')"
  echo "  Recovery started:       $(get_metric 'recovery_start')"
  echo "  Recovery completed:     $(get_metric 'recovery_end')"
  echo "  Final verification:     $(get_metric 'final_verification_time')"
  echo ""

  # Calculate RTO in seconds
  local incident_epoch final_verification_epoch
  incident_epoch=$(get_metric 'incident_epoch')
  final_verification_epoch=$(get_metric 'final_verification_epoch')

  echo "CALCULATED METRICS:"
  if [ -n "$incident_epoch" ] && [ -n "$final_verification_epoch" ]; then
    local rto_seconds=$((final_verification_epoch - incident_epoch))
    echo "  RTO (recovery time): ${rto_seconds} seconds"
    echo "    = Time from incident to restored and verified current version"
  fi
  echo ""

  echo "DEFINITIONS:"
  echo ""
  echo "  RPO (Recovery Point Objective):"
  echo "    With S3 versioning, you can recover ANY previous version that hasn't"
  echo "    been permanently deleted. However, RPO is NOT automatically zero."
  echo ""
  echo "    If you restore to Version 1, all changes made in Version 2 are lost."
  echo "    The actual data loss depends on WHICH version you choose to restore."
  echo ""
  echo "    In this demo, restoring V1 means data created between V1 and V2"
  echo "    ($(get_metric 'v1_timestamp') to $(get_metric 'v2_timestamp')) would be lost."
  echo ""
  echo "  RTO (Recovery Time Objective):"
  echo "    Time from incident detection to data restored and verified."
  echo ""
  echo "NOTE: S3 versioning preserves versions until explicitly deleted."
  echo "      Lifecycle policies or manual deletion can remove old versions."
}

cleanup_test_data() {
  echo ""
  echo "============================================"
  echo "Cleanup"
  echo "============================================"

  log_info "Cleaning up test data for prefix: $TEST_PREFIX"

  # Trailing slash: match only keys inside this run's "folder", never a sibling
  # prefix that merely starts with the same characters.
  if ! delete_all_versions "$BUCKET_NAME" "$TEST_PREFIX/"; then
    log_error "Cleanup failed"
    return 1
  fi

  if ! verify_cleanup "$BUCKET_NAME" "$TEST_PREFIX/"; then
    log_error "Cleanup verification failed"
    return 1
  fi

  log_info "Cleanup complete and verified"
  return 0
}

# -----------------------------------------------------------------------------
# Main
# -----------------------------------------------------------------------------

main() {
  echo "============================================"
  echo "S3 Versioning Recovery Demo"
  echo "============================================"
  echo "Bucket:  $BUCKET_NAME"
  echo "Region:  $REGION"
  echo "Prefix:  $TEST_PREFIX"
  echo "Started: $(timestamp)"
  echo "============================================"

  validate_inputs

  # Run all steps, tracking failures
  if ! step1_create_original; then
    DEMO_FAILED=true
  fi

  if [ "$DEMO_FAILED" = false ]; then
    if ! step2_create_updated; then
      DEMO_FAILED=true
    fi
  fi

  if [ "$DEMO_FAILED" = false ]; then
    if ! step3_simulate_deletion; then
      DEMO_FAILED=true
    fi
  fi

  if [ "$DEMO_FAILED" = false ]; then
    if ! step4_list_versions; then
      DEMO_FAILED=true
    fi
  fi

  if [ "$DEMO_FAILED" = false ]; then
    if ! step5_recover_version1; then
      DEMO_FAILED=true
    fi
  fi

  if [ "$DEMO_FAILED" = false ]; then
    if ! step6_restore_as_current; then
      DEMO_FAILED=true
    fi
  fi

  print_summary

  echo ""
  if [ "$DEMO_FAILED" = true ]; then
    log_error "Demo completed with failures"
  fi

  # Always offer cleanup for the specific prefix used in this run
  echo ""
  echo "Test prefix for this run: $TEST_PREFIX"
  echo "Note: Re-running this script will create a NEW prefix, not clean up this one."
  echo ""
  read -r -p "Clean up test data for prefix '$TEST_PREFIX'? (y/N): " cleanup_response
  if [[ "$cleanup_response" =~ ^[Yy]$ ]]; then
    if ! cleanup_test_data; then
      log_error "Cleanup failed - manual intervention may be required"
      echo "Prefix to clean: $TEST_PREFIX/"
      exit 1
    fi
  else
    echo ""
    echo "To clean up later, you must delete all versions under prefix: $TEST_PREFIX/"
    echo "See the README section 'S3 Versioning & Recovery Demo > Cleanup' for the manual procedure."
    echo "This script cannot clean up a prefix from a previous run."
  fi

  if [ "$DEMO_FAILED" = true ]; then
    exit 1
  fi
}

main "$@"
