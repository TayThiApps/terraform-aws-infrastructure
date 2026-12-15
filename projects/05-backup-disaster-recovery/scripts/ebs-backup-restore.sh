#!/bin/bash
# =============================================================================
# EBS Snapshot Backup & Restore Demo
# =============================================================================
# This script demonstrates EBS snapshot creation, simulated data loss,
# and recovery with integrity verification.
#
# Prerequisites:
# - AWS CLI configured with appropriate permissions
# - Terraform outputs available (instance_id, data_volume_id)
# - EC2 instance running with SSM access
# - nvme-cli installed on EC2 (included in user data)
#
# Compatibility:
# - macOS Bash 3.2+
# - Linux Bash 4.0+
#
# Usage:
#   ./ebs-backup-restore.sh <instance_id> <volume_id> <region>
#
# Example:
#   ./ebs-backup-restore.sh i-0abc123def456 vol-0abc123def456 us-east-1
# =============================================================================

set -euo pipefail

# -----------------------------------------------------------------------------
# Configuration
# -----------------------------------------------------------------------------

INSTANCE_ID="${1:-}"
VOLUME_ID="${2:-}"
REGION="${3:-us-east-1}"
TEST_DATA_SIZE_MB=50
MOUNT_POINT="/mnt/data"
RESTORED_MOUNT="/mnt/restored"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Track resources for cleanup
SNAPSHOT_ID=""
RESTORED_VOLUME_ID=""
DATA_DEVICE=""
RESTORED_DEVICE=""
FILESYSTEM_FROZEN=false
DEMO_FAILED=false

# Metrics storage (Bash 3.2 compatible - explicit variables, no eval)
METRIC_data_creation_start=""
METRIC_original_checksum=""
METRIC_last_recoverable_state=""
METRIC_last_recoverable_epoch=""
METRIC_snapshot_start=""
METRIC_snapshot_end=""
METRIC_snapshot_id=""
METRIC_incident_time=""
METRIC_incident_epoch=""
METRIC_recovery_start=""
METRIC_recovery_end=""
METRIC_recovery_end_epoch=""
METRIC_restored_volume_id=""
METRIC_restored_checksum=""
METRIC_verification_result=""
METRIC_data_device=""

# -----------------------------------------------------------------------------
# Metrics Functions (no eval)
# -----------------------------------------------------------------------------

record_metric() {
  local name="$1"
  local value="$2"
  case "$name" in
    data_creation_start) METRIC_data_creation_start="$value" ;;
    original_checksum) METRIC_original_checksum="$value" ;;
    last_recoverable_state) METRIC_last_recoverable_state="$value" ;;
    last_recoverable_epoch) METRIC_last_recoverable_epoch="$value" ;;
    snapshot_start) METRIC_snapshot_start="$value" ;;
    snapshot_end) METRIC_snapshot_end="$value" ;;
    snapshot_id) METRIC_snapshot_id="$value" ;;
    incident_time) METRIC_incident_time="$value" ;;
    incident_epoch) METRIC_incident_epoch="$value" ;;
    recovery_start) METRIC_recovery_start="$value" ;;
    recovery_end) METRIC_recovery_end="$value" ;;
    recovery_end_epoch) METRIC_recovery_end_epoch="$value" ;;
    restored_volume_id) METRIC_restored_volume_id="$value" ;;
    restored_checksum) METRIC_restored_checksum="$value" ;;
    verification_result) METRIC_verification_result="$value" ;;
    data_device) METRIC_data_device="$value" ;;
    *) log_warn "Unknown metric: $name" ;;
  esac
  echo "  METRIC: $name = $value"
}

get_metric() {
  local name="$1"
  case "$name" in
    data_creation_start) echo "$METRIC_data_creation_start" ;;
    original_checksum) echo "$METRIC_original_checksum" ;;
    last_recoverable_state) echo "$METRIC_last_recoverable_state" ;;
    last_recoverable_epoch) echo "$METRIC_last_recoverable_epoch" ;;
    snapshot_start) echo "$METRIC_snapshot_start" ;;
    snapshot_end) echo "$METRIC_snapshot_end" ;;
    snapshot_id) echo "$METRIC_snapshot_id" ;;
    incident_time) echo "$METRIC_incident_time" ;;
    incident_epoch) echo "$METRIC_incident_epoch" ;;
    recovery_start) echo "$METRIC_recovery_start" ;;
    recovery_end) echo "$METRIC_recovery_end" ;;
    recovery_end_epoch) echo "$METRIC_recovery_end_epoch" ;;
    restored_volume_id) echo "$METRIC_restored_volume_id" ;;
    restored_checksum) echo "$METRIC_restored_checksum" ;;
    verification_result) echo "$METRIC_verification_result" ;;
    data_device) echo "$METRIC_data_device" ;;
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

# Emergency unfreeze handler for signals
emergency_unfreeze() {
  echo ""
  log_error "Signal received - attempting emergency filesystem unfreeze"
  if [ "$FILESYSTEM_FROZEN" = true ]; then
    log_warn "Filesystem is frozen at $MOUNT_POINT"
    log_warn "Attempting to unfreeze..."
    if run_on_ec2 "fsfreeze -u $MOUNT_POINT" 2>/dev/null; then
      FILESYSTEM_FROZEN=false
      log_info "Filesystem unfrozen successfully"
    else
      log_error "CRITICAL: Failed to unfreeze filesystem!"
      log_error "Manual recovery required:"
      log_error "  aws ssm start-session --target $INSTANCE_ID --region $REGION"
      log_error "  Then run: sudo fsfreeze -u $MOUNT_POINT"
    fi
  fi
  print_cleanup_commands
  exit 130
}

# Set up signal handlers
trap emergency_unfreeze INT TERM

# Print pending resources and cleanup commands
print_cleanup_commands() {
  echo ""
  echo -e "${RED}============================================${NC}"
  echo -e "${RED}Resources Requiring Cleanup${NC}"
  echo -e "${RED}============================================${NC}"
  echo ""

  local has_resources=false

  if [ "$FILESYSTEM_FROZEN" = true ]; then
    has_resources=true
    echo "# CRITICAL: Filesystem is frozen! Unfreeze first:"
    echo "aws ssm start-session --target $INSTANCE_ID --region $REGION"
    echo "# Then run: sudo fsfreeze -u $MOUNT_POINT"
    echo ""
  fi

  if [ -n "$RESTORED_DEVICE" ]; then
    has_resources=true
    echo "# Restored volume: VERIFY the mount source BEFORE unmounting."
    echo "# Never unmount a filesystem that does not belong to this demo."
    echo "aws ssm start-session --target $INSTANCE_ID --region $REGION"
    echo "# Then run on the instance:"
    echo "#   findmnt -n -o SOURCE --mountpoint $RESTORED_MOUNT"
    echo "# Unmount ONLY if the printed source is exactly: $RESTORED_DEVICE"
    echo "#   sudo umount $RESTORED_MOUNT"
    echo "# If it is empty, nothing is mounted. If it differs, do NOT unmount: it is not ours."
    echo ""
  fi

  if [ -n "$RESTORED_VOLUME_ID" ]; then
    has_resources=true
    echo "# Detach and delete restored volume:"
    echo "aws ec2 detach-volume --volume-id $RESTORED_VOLUME_ID --region $REGION"
    echo "aws ec2 wait volume-available --volume-ids $RESTORED_VOLUME_ID --region $REGION"
    echo "aws ec2 delete-volume --volume-id $RESTORED_VOLUME_ID --region $REGION"
    echo ""
  fi

  if [ -n "$SNAPSHOT_ID" ]; then
    has_resources=true
    echo "# Delete snapshot:"
    echo "aws ec2 delete-snapshot --snapshot-id $SNAPSHOT_ID --region $REGION"
    echo ""
  fi

  # Always show original volume unmount instructions if DATA_DEVICE is set
  if [ -n "$DATA_DEVICE" ]; then
    has_resources=true
    echo "# Original data volume: VERIFY the mount source BEFORE unmounting."
    echo "# (DO NOT detach or delete - belongs to lab infrastructure)"
    echo "aws ssm start-session --target $INSTANCE_ID --region $REGION"
    echo "# Then run on the instance:"
    echo "#   findmnt -n -o SOURCE --mountpoint $MOUNT_POINT"
    echo "# Unmount ONLY if the printed source is exactly: $DATA_DEVICE"
    echo "#   sudo umount $MOUNT_POINT"
    echo "# If it is empty, nothing is mounted. If it differs, do NOT unmount: it is not ours."
    echo ""
    echo "# NOTE: The original data volume ($VOLUME_ID) is part of the lab infrastructure."
    echo "#       Only unmount it - do NOT detach or delete it."
    echo ""
  fi

  if [ "$has_resources" = false ]; then
    echo "No AWS resources were created."
  fi
}

# Mark failure and return 1 to signal error to caller
# For critical errors (filesystem frozen), exits immediately with manual instructions
# Callers MUST check return value or use: fail_demo "msg" && return 1
fail_demo() {
  local message="$1"
  local is_critical="${2:-false}"

  DEMO_FAILED=true
  log_error "$message"

  if [ "$is_critical" = true ] || [ "$FILESYSTEM_FROZEN" = true ]; then
    log_error "CRITICAL: Cannot continue - manual intervention required"
    if [ "$FILESYSTEM_FROZEN" = true ]; then
      log_error "Filesystem remains frozen at $MOUNT_POINT"
    fi
    print_cleanup_commands
    exit 1
  fi

  # Return 1 to signal failure
  return 1
}

# Wait for volume state with polling
wait_for_volume_state() {
  local vol_id="$1"
  local target_state="$2"
  local timeout="${3:-300}"
  local elapsed=0
  local interval=5
  local state=""

  log_info "Waiting for volume $vol_id to reach state: $target_state"

  while [ $elapsed -lt $timeout ]; do
    local aws_output
    local aws_exit_code=0
    aws_output=$(aws ec2 describe-volumes \
      --volume-ids "$vol_id" \
      --query 'Volumes[0].State' \
      --output text \
      --region "$REGION" 2>&1) || aws_exit_code=$?

    if [ $aws_exit_code -ne 0 ]; then
      log_error "AWS CLI error describing volume: $aws_output"
      return 1
    fi

    state="$aws_output"

    if [ "$state" = "$target_state" ]; then
      log_info "Volume reached state: $target_state (${elapsed}s)"
      return 0
    fi

    sleep $interval
    elapsed=$((elapsed + interval))
  done

  log_error "Timeout waiting for volume state: $target_state (current: ${state:-unknown})"
  return 1
}

# Wait for snapshot completion
wait_for_snapshot() {
  local snap_id="$1"
  local timeout="${2:-600}"
  local elapsed=0
  local interval=10
  local state=""

  log_info "Waiting for snapshot $snap_id to complete"

  while [ $elapsed -lt $timeout ]; do
    local aws_output
    local aws_exit_code=0
    aws_output=$(aws ec2 describe-snapshots \
      --snapshot-ids "$snap_id" \
      --query 'Snapshots[0].[State,Progress]' \
      --output text \
      --region "$REGION" 2>&1) || aws_exit_code=$?

    if [ $aws_exit_code -ne 0 ]; then
      log_error "AWS CLI error describing snapshot: $aws_output"
      return 1
    fi

    state=$(echo "$aws_output" | awk '{print $1}')
    local progress
    progress=$(echo "$aws_output" | awk '{print $2}')

    echo "  Snapshot state: $state, progress: $progress"

    if [ "$state" = "completed" ]; then
      log_info "Snapshot completed (${elapsed}s)"
      return 0
    elif [ "$state" = "error" ]; then
      log_error "Snapshot failed with error state"
      return 1
    fi

    sleep $interval
    elapsed=$((elapsed + interval))
  done

  log_error "Timeout waiting for snapshot completion"
  return 1
}

# Wait for volume attachment state with proper error differentiation
wait_for_attachment() {
  local vol_id="$1"
  local target_state="$2"
  local timeout="${3:-120}"
  local elapsed=0
  local interval=5

  log_info "Waiting for volume attachment state: $target_state"

  while [ $elapsed -lt $timeout ]; do
    local aws_output
    local aws_exit_code=0
    aws_output=$(aws ec2 describe-volumes \
      --volume-ids "$vol_id" \
      --query 'Volumes[0].Attachments' \
      --output json \
      --region "$REGION" 2>&1) || aws_exit_code=$?

    if [ $aws_exit_code -ne 0 ]; then
      log_error "AWS CLI error describing volume: $aws_output"
      return 1
    fi

    # Check if attachments array is empty or null
    local attachment_count
    attachment_count=$(echo "$aws_output" | grep -c '"State"' 2>/dev/null) || attachment_count=0

    if [ "$target_state" = "detached" ]; then
      # For detached state, we want no attachments
      if [ "$attachment_count" -eq 0 ] || [ "$aws_output" = "[]" ] || [ "$aws_output" = "null" ]; then
        log_info "Volume is detached (${elapsed}s)"
        return 0
      fi
    else
      # For attached state, check the actual state
      local state
      state=$(echo "$aws_output" | grep -o '"State": "[^"]*"' | head -1 | cut -d'"' -f4) || state=""

      if [ "$state" = "$target_state" ]; then
        log_info "Attachment reached state: $target_state (${elapsed}s)"
        return 0
      fi
    fi

    sleep $interval
    elapsed=$((elapsed + interval))
  done

  log_error "Timeout waiting for attachment state: $target_state"
  return 1
}

# Execute command on EC2 via SSM with proper JSON escaping
run_on_ec2() {
  local command="$1"
  local timeout="${2:-60}"

  # Write command to temp file for proper JSON escaping
  local temp_cmd_file
  temp_cmd_file=$(mktemp)
  printf '%s' "$command" > "$temp_cmd_file"

  # Create properly escaped JSON using jq
  local json_command
  if command -v jq &>/dev/null; then
    json_command=$(jq -Rs '{"commands": [.]}' < "$temp_cmd_file")
  else
    log_error "jq is required for SSM command execution"
    rm -f "$temp_cmd_file"
    return 1
  fi
  rm -f "$temp_cmd_file"

  local cmd_id
  local aws_exit_code=0
  cmd_id=$(aws ssm send-command \
    --instance-ids "$INSTANCE_ID" \
    --document-name "AWS-RunShellScript" \
    --parameters "$json_command" \
    --timeout-seconds "$timeout" \
    --query 'Command.CommandId' \
    --output text \
    --region "$REGION" 2>&1) || aws_exit_code=$?

  if [ $aws_exit_code -ne 0 ]; then
    log_error "Failed to send SSM command: $cmd_id"
    return 1
  fi

  # Poll for command completion
  local status="Pending"
  local wait_time=0
  local poll_interval=2

  while [ $wait_time -lt $timeout ]; do
    sleep $poll_interval
    wait_time=$((wait_time + poll_interval))

    local invocation_result
    aws_exit_code=0
    invocation_result=$(aws ssm get-command-invocation \
      --command-id "$cmd_id" \
      --instance-id "$INSTANCE_ID" \
      --output json \
      --region "$REGION" 2>&1) || aws_exit_code=$?

    if [ $aws_exit_code -ne 0 ]; then
      # Command may not be ready yet
      continue
    fi

    status=$(echo "$invocation_result" | jq -r '.Status // "Pending"')

    case "$status" in
      Success)
        # Return stdout content only
        echo "$invocation_result" | jq -r '.StandardOutputContent // ""'
        return 0
        ;;
      Failed|Cancelled|TimedOut|Cancelling)
        log_error "SSM command failed with status: $status"
        local stderr
        stderr=$(echo "$invocation_result" | jq -r '.StandardErrorContent // ""')
        if [ -n "$stderr" ]; then
          log_error "Command stderr: $stderr"
        fi
        return 1
        ;;
      InProgress|Pending|Delayed)
        # Continue waiting
        ;;
    esac
  done

  log_error "Timeout waiting for SSM command to complete (status: $status)"
  return 1
}

# Verify volume is the expected data volume
verify_volume_attachment() {
  local vol_id="$1"
  local instance_id="$2"

  local aws_output
  local aws_exit_code=0
  aws_output=$(aws ec2 describe-volumes \
    --volume-ids "$vol_id" \
    --query 'Volumes[0].Attachments[0].[InstanceId,Device,State]' \
    --output text \
    --region "$REGION" 2>&1) || aws_exit_code=$?

  if [ $aws_exit_code -ne 0 ]; then
    log_error "Failed to describe volume attachments: $aws_output"
    return 1
  fi

  local attached_instance attached_device attached_state
  attached_instance=$(echo "$aws_output" | awk '{print $1}')
  attached_device=$(echo "$aws_output" | awk '{print $2}')
  attached_state=$(echo "$aws_output" | awk '{print $3}')

  if [ "$attached_instance" != "$instance_id" ]; then
    log_error "Volume $vol_id is not attached to instance $instance_id (attached to: $attached_instance)"
    return 1
  fi

  if [ "$attached_state" != "attached" ]; then
    log_error "Volume $vol_id attachment state is not 'attached' (state: $attached_state)"
    return 1
  fi

  # Verify it's not a root volume
  case "$attached_device" in
    /dev/sda*|/dev/xvda*|/dev/nvme0n1)
      log_error "Volume $vol_id appears to be a root volume (device: $attached_device)"
      return 1
      ;;
  esac

  log_info "Verified: Volume $vol_id attached to $instance_id as $attached_device"
  return 0
}

# Find EBS device by Volume ID on EC2 (NVMe)
find_device_on_ec2() {
  local vol_id="$1"
  local nvme_serial="${vol_id//-/}"

  local find_script="found=''; for dev in /dev/nvme*n1; do [ -b \"\$dev\" ] || continue; serial=\$(nvme id-ctrl \"\$dev\" 2>/dev/null | grep -i 'sn' | awk '{print \$3}'); case \"\$serial\" in *${nvme_serial}*) found=\"\$dev\"; break;; esac; done; echo \"\${found:-NOT_FOUND}\""

  run_on_ec2 "$find_script"
}

# Inspect a mount point on the EC2 instance and report WHAT is mounted there.
# Sets two globals (no subshell, so values survive):
#   MOUNT_CHECK_STATUS: MOUNTED | NOT_MOUNTED | CHECK_FAILED
#   MOUNT_CHECK_SOURCE: source device when MOUNTED, otherwise empty
# Returns 0 when the check produced a definite answer (MOUNTED/NOT_MOUNTED),
# 1 when it could not be verified (CHECK_FAILED).
MOUNT_CHECK_STATUS="CHECK_FAILED"
MOUNT_CHECK_SOURCE=""

check_mount_point() {
  local mp="$1"
  MOUNT_CHECK_STATUS="CHECK_FAILED"
  MOUNT_CHECK_SOURCE=""

  # Last matching entry in /proc/self/mounts is the topmost mount at that path
  local remote_cmd="awk -v mp='$mp' '\$2==mp {src=\$1} END {if (src!=\"\") print \"MOUNTED:\" src; else print \"NOT_MOUNTED\"}' /proc/self/mounts"

  local mount_check_output
  local ssm_exit=0
  mount_check_output=$(run_on_ec2 "$remote_cmd") || ssm_exit=$?

  if [ $ssm_exit -ne 0 ]; then
    log_error "SSM command failed while checking mount point $mp (exit: $ssm_exit)"
    return 1
  fi

  mount_check_output=$(echo "$mount_check_output" | tr -d '[:space:]')

  case "$mount_check_output" in
    NOT_MOUNTED)
      MOUNT_CHECK_STATUS="NOT_MOUNTED"
      return 0
      ;;
    MOUNTED:?*)
      MOUNT_CHECK_STATUS="MOUNTED"
      MOUNT_CHECK_SOURCE="${mount_check_output#MOUNTED:}"
      return 0
      ;;
    *)
      log_error "Unexpected mount check output for $mp: '$mount_check_output'"
      return 1
      ;;
  esac
}

# Require that a mount point is free BEFORE this script mounts anything there.
# A mount that already exists is never assumed to belong to this demo:
# it is reported and left untouched.
require_free_mount_point() {
  local mp="$1"
  local label="$2"

  if ! check_mount_point "$mp"; then
    log_error "Cannot verify that $mp is free ($label) - refusing to mount"
    return 1
  fi

  if [ "$MOUNT_CHECK_STATUS" = "MOUNTED" ]; then
    log_error "$mp is already in use (source: $MOUNT_CHECK_SOURCE) - refusing to mount $label"
    log_error "This pre-existing mount will NOT be unmounted or modified by this script"
    log_error "Free the mount point manually, then re-run the demo"
    return 1
  fi

  log_info "Mount point $mp is free"
  return 0
}

# Unmount a mount point ONLY if it is confirmed to belong to this demo.
#   $1 mount point, $2 expected source device, $3 human-readable label
# Return 0 only when the mount point is confirmed NOT mounted afterwards.
# Return 1 (without running umount) on SSM failure, unidentifiable source or mismatch.
safe_unmount() {
  local mp="$1"
  local expected_device="$2"
  local label="$3"

  if ! check_mount_point "$mp"; then
    log_error "$label: cannot verify what is mounted at $mp - NOT unmounting"
    return 1
  fi

  if [ "$MOUNT_CHECK_STATUS" = "NOT_MOUNTED" ]; then
    log_info "$label: nothing mounted at $mp"
    return 0
  fi

  # MOUNTED: only proceed if the source is exactly the device of this demo
  if [ "$MOUNT_CHECK_SOURCE" != "$expected_device" ]; then
    log_error "$label: device mismatch at $mp (expected $expected_device, found $MOUNT_CHECK_SOURCE)"
    log_error "$label: this filesystem is not ours - NOT unmounting"
    return 1
  fi

  log_info "$label: $mp is mounted from $expected_device - unmounting"
  local umount_exit=0
  run_on_ec2 "umount $mp" >/dev/null || umount_exit=$?

  if [ $umount_exit -ne 0 ]; then
    log_error "$label: umount of $mp failed (exit: $umount_exit)"
    return 1
  fi

  # Confirm the result instead of trusting the exit code alone
  if ! check_mount_point "$mp"; then
    log_error "$label: cannot confirm that $mp is unmounted"
    return 1
  fi

  if [ "$MOUNT_CHECK_STATUS" != "NOT_MOUNTED" ]; then
    log_error "$label: $mp is still mounted after umount (source: $MOUNT_CHECK_SOURCE)"
    return 1
  fi

  log_info "$label: unmounted and confirmed"
  return 0
}

# -----------------------------------------------------------------------------
# Validation
# -----------------------------------------------------------------------------

validate_inputs() {
  if [ -z "$INSTANCE_ID" ] || [ -z "$VOLUME_ID" ]; then
    echo "Usage: $0 <instance_id> <volume_id> [region]"
    echo ""
    echo "Example:"
    echo "  $0 i-0abc123def456 vol-0abc123def456 us-east-1"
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

  # Verify instance exists and is running
  local instance_state
  local aws_exit_code=0
  instance_state=$(aws ec2 describe-instances \
    --instance-ids "$INSTANCE_ID" \
    --query 'Reservations[0].Instances[0].State.Name' \
    --output text \
    --region "$REGION" 2>&1) || aws_exit_code=$?

  if [ $aws_exit_code -ne 0 ]; then
    log_error "Failed to describe instance: $instance_state"
    exit 1
  fi

  if [ "$instance_state" != "running" ]; then
    log_error "Instance $INSTANCE_ID is not running (state: $instance_state)"
    exit 1
  fi

  # Verify volume exists and is attached to this instance
  verify_volume_attachment "$VOLUME_ID" "$INSTANCE_ID" || exit 1

  log_info "Validation passed"
}

# -----------------------------------------------------------------------------
# Test Steps
# -----------------------------------------------------------------------------

step1_prepare_data() {
  echo ""
  echo "============================================"
  echo "Step 1: Prepare Test Data"
  echo "============================================"

  # Find data volume device
  log_info "Finding data volume device..."
  local device
  device=$(find_device_on_ec2 "$VOLUME_ID")
  device=$(echo "$device" | tr -d '[:space:]')

  if [ "$device" = "NOT_FOUND" ] || [ -z "$device" ]; then
    fail_demo "Could not find device for volume $VOLUME_ID" || return 1
  fi
  log_info "Found device: $device"
  # DATA_DEVICE is assigned only right before mounting (after the mount point
  # is confirmed free), so cleanup never acts on a mount this script did not create.
  record_metric "data_device" "$device"

  # Verify device matches volume
  log_info "Verifying device matches expected volume..."
  local verify_result
  verify_result=$(run_on_ec2 "nvme id-ctrl $device 2>/dev/null | grep -i 'sn' | awk '{print \$3}'") || {
    fail_demo "Failed to verify device $device" || return 1
  }
  verify_result=$(echo "$verify_result" | tr -d '[:space:]')
  local expected_serial="${VOLUME_ID//-/}"

  case "$verify_result" in
    *"$expected_serial"*)
      log_info "Device verified: serial contains $expected_serial"
      ;;
    *)
      fail_demo "Device $device serial '$verify_result' does not match volume $VOLUME_ID" || return 1
      ;;
  esac

  # Check if volume has a filesystem - distinguish between no FS and detection failure
  log_info "Checking filesystem on device..."
  local blkid_output
  local blkid_exit_code=0
  blkid_output=$(run_on_ec2 "blkid -o value -s TYPE $device; echo \"EXIT_CODE=\$?\"") || {
    fail_demo "Failed to run blkid on $device" || return 1
  }

  # Parse exit code from output
  local fs_type=""
  local blkid_code=""
  fs_type=$(echo "$blkid_output" | grep -v "EXIT_CODE=" | tr -d '[:space:]')
  blkid_code=$(echo "$blkid_output" | grep "EXIT_CODE=" | cut -d= -f2 | tr -d '[:space:]')

  if [ "$blkid_code" = "0" ] && [ -n "$fs_type" ]; then
    log_info "Existing filesystem detected: $fs_type"
  elif [ "$blkid_code" = "2" ]; then
    # Exit code 2 means no filesystem found - safe to format
    log_info "No filesystem found (blkid exit code 2), formatting with XFS..."
    run_on_ec2 "mkfs.xfs $device" || {
      fail_demo "Failed to format device $device" || return 1
    }
  else
    # Any other exit code is ambiguous - do not format
    log_error "blkid returned unexpected code $blkid_code for $device"
    log_error "Cannot determine filesystem status - refusing to format"
    fail_demo "Ambiguous filesystem detection on $device (blkid code: $blkid_code, output: '$fs_type')" || return 1
  fi

  # Mount volume - the mount point must be free; never take over or touch an existing mount
  log_info "Checking that $MOUNT_POINT is free..."
  if ! require_free_mount_point "$MOUNT_POINT" "original data volume"; then
    fail_demo "Mount point $MOUNT_POINT is occupied or cannot be verified - aborting without modifying it" || return 1
  fi

  # From here on this script owns the mount attempt: track the device so cleanup
  # can verify it (by source device) even if the mount command result is ambiguous.
  DATA_DEVICE="$device"

  log_info "Mounting volume..."
  run_on_ec2 "mkdir -p $MOUNT_POINT && mount $device $MOUNT_POINT" || {
    fail_demo "Failed to mount $device at $MOUNT_POINT" || return 1
  }

  # Create test data
  log_info "Creating ${TEST_DATA_SIZE_MB}MB test data..."
  record_metric "data_creation_start" "$(timestamp)"

  run_on_ec2 "dd if=/dev/urandom of=$MOUNT_POINT/test-data.bin bs=1M count=$TEST_DATA_SIZE_MB status=none" || {
    fail_demo "Failed to create test data" || return 1
  }

  # Calculate and store checksum
  log_info "Calculating SHA256 checksum..."
  local checksum
  checksum=$(run_on_ec2 "sha256sum $MOUNT_POINT/test-data.bin | cut -d' ' -f1") || {
    fail_demo "Failed to calculate checksum" || return 1
  }
  checksum=$(echo "$checksum" | tr -d '[:space:]')

  if [ -z "$checksum" ] || [ ${#checksum} -ne 64 ]; then
    fail_demo "Invalid checksum returned: '$checksum'" || return 1
  fi

  record_metric "original_checksum" "$checksum"
  log_info "Original checksum: $checksum"

  # Sync to ensure data is on disk
  log_info "Syncing filesystem buffers to disk..."
  run_on_ec2 "sync && sync -f $MOUNT_POINT" || {
    fail_demo "Failed to sync filesystem" || return 1
  }

  log_info "Data prepared and synced successfully"
}

step2_create_snapshot() {
  echo ""
  echo "============================================"
  echo "Step 2: Create EBS Snapshot"
  echo "============================================"

  # Final sync before snapshot
  log_info "Final sync before snapshot..."
  run_on_ec2 "sync" || {
    fail_demo "Failed to sync filesystem before snapshot" || return 1
  }

  # Try to freeze filesystem for consistent snapshot
  log_info "Attempting to freeze filesystem for consistency..."
  local freeze_available
  freeze_available=$(run_on_ec2 "command -v fsfreeze >/dev/null 2>&1 && echo 'yes' || echo 'no'") || freeze_available="no"
  freeze_available=$(echo "$freeze_available" | tr -d '[:space:]')

  if [ "$freeze_available" = "yes" ]; then
    if run_on_ec2 "fsfreeze -f $MOUNT_POINT"; then
      FILESYSTEM_FROZEN=true
      log_info "Filesystem frozen successfully"
    else
      log_error "CRITICAL: fsfreeze -f failed"
      fail_demo "Cannot freeze filesystem - snapshot would be inconsistent" || return 1
    fi
  else
    log_warn "fsfreeze not available, snapshot will be crash-consistent only"
  fi

  # Record last recoverable state AFTER sync/freeze, BEFORE snapshot
  record_metric "last_recoverable_state" "$(timestamp)"
  record_metric "last_recoverable_epoch" "$(epoch_seconds)"

  # Record snapshot start
  record_metric "snapshot_start" "$(timestamp)"

  log_info "Creating snapshot..."
  local snapshot_result
  local aws_exit_code=0
  snapshot_result=$(aws ec2 create-snapshot \
    --volume-id "$VOLUME_ID" \
    --description "Backup DR test - $(timestamp)" \
    --tag-specifications "ResourceType=snapshot,Tags=[{Key=Name,Value=backup-dr-test},{Key=Purpose,Value=backup-testing},{Key=SourceVolume,Value=$VOLUME_ID}]" \
    --query 'SnapshotId' \
    --output text \
    --region "$REGION" 2>&1) || aws_exit_code=$?

  # Unfreeze filesystem immediately after snapshot is initiated
  if [ "$FILESYSTEM_FROZEN" = true ]; then
    log_info "Unfreezing filesystem..."
    if run_on_ec2 "fsfreeze -u $MOUNT_POINT"; then
      FILESYSTEM_FROZEN=false
      log_info "Filesystem unfrozen"
    else
      # fsfreeze -u failed - this is critical, do not continue
      log_error "CRITICAL: Failed to unfreeze filesystem!"
      log_error "Filesystem remains frozen at $MOUNT_POINT"
      log_error "Manual recovery required:"
      log_error "  aws ssm start-session --target $INSTANCE_ID --region $REGION"
      log_error "  Then run: sudo fsfreeze -u $MOUNT_POINT"
      DEMO_FAILED=true
      print_cleanup_commands
      exit 1
    fi
  fi

  if [ $aws_exit_code -ne 0 ]; then
    fail_demo "Failed to create snapshot: $snapshot_result" || return 1
  fi

  SNAPSHOT_ID="$snapshot_result"
  log_info "Snapshot ID: $SNAPSHOT_ID"
  record_metric "snapshot_id" "$SNAPSHOT_ID"

  # Wait for completion
  if ! wait_for_snapshot "$SNAPSHOT_ID"; then
    fail_demo "Snapshot failed to complete" || return 1
  fi

  record_metric "snapshot_end" "$(timestamp)"
  log_info "Snapshot completed successfully"
}

step3_simulate_disaster() {
  echo ""
  echo "============================================"
  echo "Step 3: Simulate Data Loss (Disaster)"
  echo "============================================"

  log_warn "Simulating data corruption/deletion..."

  record_metric "incident_time" "$(timestamp)"
  record_metric "incident_epoch" "$(epoch_seconds)"

  # Delete the test data
  run_on_ec2 "rm -f $MOUNT_POINT/test-data.bin && sync" || {
    fail_demo "Failed to simulate data deletion" || return 1
  }

  log_info "Data deleted - disaster simulated"

  # Verify deletion - this MUST succeed for the demo to be valid
  local exists
  exists=$(run_on_ec2 "[ -f $MOUNT_POINT/test-data.bin ] && echo 'EXISTS' || echo 'DELETED'") || exists="UNKNOWN"
  exists=$(echo "$exists" | tr -d '[:space:]')

  if [ "$exists" != "DELETED" ]; then
    log_error "File was not deleted correctly (status: $exists)"
    log_error "Cannot proceed with recovery demo - disaster simulation failed"
    DEMO_FAILED=true
    return 1
  fi

  log_info "Confirmed: File has been deleted"
}

step4_restore_from_snapshot() {
  echo ""
  echo "============================================"
  echo "Step 4: Restore from Snapshot"
  echo "============================================"

  record_metric "recovery_start" "$(timestamp)"

  # Get availability zone
  local az
  local aws_exit_code=0
  az=$(aws ec2 describe-instances \
    --instance-ids "$INSTANCE_ID" \
    --query 'Reservations[0].Instances[0].Placement.AvailabilityZone' \
    --output text \
    --region "$REGION" 2>&1) || aws_exit_code=$?

  if [ $aws_exit_code -ne 0 ]; then
    fail_demo "Failed to get instance availability zone: $az" || return 1
  fi

  log_info "Creating restored volume in $az..."
  local volume_result
  aws_exit_code=0
  volume_result=$(aws ec2 create-volume \
    --snapshot-id "$SNAPSHOT_ID" \
    --availability-zone "$az" \
    --volume-type gp3 \
    --tag-specifications "ResourceType=volume,Tags=[{Key=Name,Value=backup-dr-restored},{Key=Purpose,Value=backup-testing},{Key=SourceSnapshot,Value=$SNAPSHOT_ID}]" \
    --query 'VolumeId' \
    --output text \
    --region "$REGION" 2>&1) || aws_exit_code=$?

  if [ $aws_exit_code -ne 0 ]; then
    fail_demo "Failed to create volume from snapshot: $volume_result" || return 1
  fi

  RESTORED_VOLUME_ID="$volume_result"
  log_info "Restored volume ID: $RESTORED_VOLUME_ID"
  record_metric "restored_volume_id" "$RESTORED_VOLUME_ID"

  # Wait for volume to be available
  if ! wait_for_volume_state "$RESTORED_VOLUME_ID" "available"; then
    fail_demo "Restored volume failed to become available" || return 1
  fi

  # Attach to instance
  log_info "Attaching restored volume..."
  aws_exit_code=0
  local attach_result
  attach_result=$(aws ec2 attach-volume \
    --volume-id "$RESTORED_VOLUME_ID" \
    --instance-id "$INSTANCE_ID" \
    --device "/dev/sdg" \
    --region "$REGION" 2>&1) || aws_exit_code=$?

  if [ $aws_exit_code -ne 0 ]; then
    fail_demo "Failed to attach restored volume: $attach_result" || return 1
  fi

  if ! wait_for_attachment "$RESTORED_VOLUME_ID" "attached"; then
    fail_demo "Restored volume failed to attach" || return 1
  fi

  log_info "Restored volume attached successfully"
}

step5_verify_recovery() {
  echo ""
  echo "============================================"
  echo "Step 5: Verify Data Integrity"
  echo "============================================"

  # Find restored device
  log_info "Finding restored volume device..."
  local device
  device=$(find_device_on_ec2 "$RESTORED_VOLUME_ID")
  device=$(echo "$device" | tr -d '[:space:]')

  if [ "$device" = "NOT_FOUND" ] || [ -z "$device" ]; then
    fail_demo "Could not find device for restored volume" || return 1
  fi
  log_info "Found restored device: $device"

  # The restore mount point must be free; never take over or touch an existing mount
  log_info "Checking that $RESTORED_MOUNT is free..."
  if ! require_free_mount_point "$RESTORED_MOUNT" "restored volume"; then
    fail_demo "Mount point $RESTORED_MOUNT is occupied or cannot be verified - aborting without modifying it" || return 1
  fi

  # Detect the filesystem type before mounting the snapshot clone. The clone
  # retains the original filesystem UUID, so XFS needs the nouuid option while
  # ext4 can be mounted read-only without it. Unknown types are refused.
  local fs_type
  fs_type=$(run_on_ec2 "blkid -o value -s TYPE $device") || {
    fail_demo "Could not identify filesystem type on restored device $device" || return 1
  }
  fs_type=$(echo "$fs_type" | tr -d '[:space:]')

  local mount_options
  case "$fs_type" in
    xfs)
      mount_options="ro,nouuid"
      ;;
    ext4)
      mount_options="ro"
      ;;
    *)
      fail_demo "Unsupported or unknown filesystem type '$fs_type' on restored device - refusing to mount" || return 1
      ;;
  esac

  # From here on this script owns the mount attempt: track the device so cleanup
  # can verify it (by source device) even if the mount command result is ambiguous.
  RESTORED_DEVICE="$device"

  # Mount restored volume read-only, using filesystem-specific options.
  log_info "Mounting restored volume read-only ($fs_type, options: $mount_options)..."
  run_on_ec2 "mkdir -p $RESTORED_MOUNT && mount -o $mount_options $device $RESTORED_MOUNT" || {
    fail_demo "Failed to mount restored volume" || return 1
  }

  # Verify file exists
  local exists
  exists=$(run_on_ec2 "[ -f $RESTORED_MOUNT/test-data.bin ] && echo 'EXISTS' || echo 'MISSING'") || exists="ERROR"
  exists=$(echo "$exists" | tr -d '[:space:]')

  if [ "$exists" != "EXISTS" ]; then
    fail_demo "Restored file not found (status: $exists)" || return 1
  fi
  log_info "Restored file exists"

  # Calculate checksum
  log_info "Calculating checksum of restored data..."
  local restored_checksum
  restored_checksum=$(run_on_ec2 "sha256sum $RESTORED_MOUNT/test-data.bin | cut -d' ' -f1") || {
    fail_demo "Failed to calculate restored file checksum" || return 1
  }
  restored_checksum=$(echo "$restored_checksum" | tr -d '[:space:]')

  record_metric "restored_checksum" "$restored_checksum"

  # Compare checksums
  echo ""
  echo "============================================"
  echo "Recovery Verification Results"
  echo "============================================"

  local original_checksum
  original_checksum=$(get_metric "original_checksum")

  echo "Original checksum:  $original_checksum"
  echo "Restored checksum:  $restored_checksum"
  echo ""

  if [ "$original_checksum" = "$restored_checksum" ]; then
    echo -e "${GREEN}✅ DATA INTEGRITY VERIFIED - Recovery successful!${NC}"
    record_metric "verification_result" "SUCCESS"
    # Record recovery end AFTER successful verification
    record_metric "recovery_end" "$(timestamp)"
    record_metric "recovery_end_epoch" "$(epoch_seconds)"
  else
    echo -e "${RED}❌ DATA INTEGRITY FAILED - Checksums do not match!${NC}"
    record_metric "verification_result" "FAILED"
    DEMO_FAILED=true
  fi
}

print_summary() {
  echo ""
  echo "============================================"
  echo "RPO/RTO Analysis"
  echo "============================================"
  echo ""
  echo "TIMESTAMPS:"
  echo "  Data created:           $(get_metric 'data_creation_start')"
  echo "  Last recoverable state: $(get_metric 'last_recoverable_state')"
  echo "  Snapshot started:       $(get_metric 'snapshot_start')"
  echo "  Snapshot completed:     $(get_metric 'snapshot_end')"
  echo "  Incident occurred:      $(get_metric 'incident_time')"
  echo "  Recovery started:       $(get_metric 'recovery_start')"
  echo "  Recovery completed:     $(get_metric 'recovery_end')"
  echo ""

  # Calculate RPO and RTO in seconds
  local last_recoverable_epoch incident_epoch recovery_end_epoch
  last_recoverable_epoch=$(get_metric 'last_recoverable_epoch')
  incident_epoch=$(get_metric 'incident_epoch')
  recovery_end_epoch=$(get_metric 'recovery_end_epoch')

  echo "CALCULATED METRICS:"
  if [ -n "$last_recoverable_epoch" ] && [ -n "$incident_epoch" ]; then
    local rpo_seconds=$((incident_epoch - last_recoverable_epoch))
    echo "  RPO (data loss window): ${rpo_seconds} seconds"
    echo "    = Time from last recoverable state to incident"
  fi

  if [ -n "$incident_epoch" ] && [ -n "$recovery_end_epoch" ]; then
    local rto_seconds=$((recovery_end_epoch - incident_epoch))
    echo "  RTO (recovery time): ${rto_seconds} seconds"
    echo "    = Time from incident to verified recovery"
  fi
  echo ""

  echo "DEFINITIONS:"
  echo ""
  echo "  RPO (Recovery Point Objective):"
  echo "    Maximum data loss, measured as time between the last recoverable"
  echo "    state and the incident. In production, RPO is determined by your"
  echo "    backup FREQUENCY, not by snapshot creation duration."
  echo ""
  echo "  RTO (Recovery Time Objective):"
  echo "    Time from incident detection to full data restoration."
  echo ""
  echo "============================================"
  echo "Resources Created"
  echo "============================================"
  echo "  Snapshot: ${SNAPSHOT_ID:-N/A}"
  echo "  Restored Volume: ${RESTORED_VOLUME_ID:-N/A}"
}

cleanup_resources() {
  echo ""
  echo "============================================"
  echo "Cleanup"
  echo "============================================"

  local cleanup_errors=0
  local restored_unmount_failed=false

  # Unmount restored volume first - only if the mount at $RESTORED_MOUNT is
  # confirmed to come from RESTORED_DEVICE (the volume created by this demo)
  if [ -n "$RESTORED_DEVICE" ]; then
    log_info "Verifying and unmounting restored volume at $RESTORED_MOUNT..."
    if safe_unmount "$RESTORED_MOUNT" "$RESTORED_DEVICE" "Restored volume"; then
      RESTORED_DEVICE=""
    else
      log_error "Restored volume mount at $RESTORED_MOUNT not confirmed cleared"
      log_error "Skipping detach/delete of the restored volume; identifiers kept"
      cleanup_errors=$((cleanup_errors + 1))
      restored_unmount_failed=true
    fi
  fi

  # Detach and delete restored volume (only if unmount was confirmed)
  if [ -n "$RESTORED_VOLUME_ID" ]; then
    if [ "$restored_unmount_failed" = true ]; then
      log_error "Skipping detach of $RESTORED_VOLUME_ID - unmount not confirmed"
    else
      log_info "Detaching restored volume $RESTORED_VOLUME_ID..."
      local aws_exit_code=0
      aws ec2 detach-volume \
        --volume-id "$RESTORED_VOLUME_ID" \
        --region "$REGION" >/dev/null 2>&1 || aws_exit_code=$?

      if [ $aws_exit_code -ne 0 ]; then
        log_warn "Detach command failed (volume may already be detached)"
      fi

      # Wait for detachment
      log_info "Waiting for volume to detach..."
      if wait_for_attachment "$RESTORED_VOLUME_ID" "detached" 120; then
        log_info "Deleting restored volume..."
        aws_exit_code=0
        if aws ec2 delete-volume --volume-id "$RESTORED_VOLUME_ID" --region "$REGION" 2>&1; then
          log_info "Restored volume deleted"
          RESTORED_VOLUME_ID=""
        else
          log_error "Failed to delete restored volume $RESTORED_VOLUME_ID"
          cleanup_errors=$((cleanup_errors + 1))
        fi
      else
        log_error "Volume did not detach in time"
        cleanup_errors=$((cleanup_errors + 1))
      fi
    fi
  fi

  # Unmount original data volume (DO NOT detach or delete - belongs to lab infrastructure)
  # Only unmount when the filesystem at $MOUNT_POINT is confirmed to come from DATA_DEVICE.
  # On SSM failure, unidentifiable source or mismatch: no umount, DATA_DEVICE is kept.
  if [ -n "$DATA_DEVICE" ]; then
    log_info "Verifying and unmounting original data volume at $MOUNT_POINT..."
    if safe_unmount "$MOUNT_POINT" "$DATA_DEVICE" "Original data volume"; then
      DATA_DEVICE=""
    else
      log_error "Original data volume mount at $MOUNT_POINT not confirmed cleared"
      cleanup_errors=$((cleanup_errors + 1))
      # Keep DATA_DEVICE set - never clear it unless the unmount is confirmed
    fi
  fi

  # Delete snapshot
  if [ -n "$SNAPSHOT_ID" ]; then
    log_info "Deleting snapshot $SNAPSHOT_ID..."
    if aws ec2 delete-snapshot --snapshot-id "$SNAPSHOT_ID" --region "$REGION" 2>&1; then
      log_info "Snapshot deleted"
      SNAPSHOT_ID=""
    else
      log_error "Failed to delete snapshot $SNAPSHOT_ID"
      cleanup_errors=$((cleanup_errors + 1))
    fi
  fi

  # Final verification - include DATA_DEVICE in the check
  # Never declare success if DATA_DEVICE is still set (mount not confirmed cleared)
  echo ""
  if [ -z "$SNAPSHOT_ID" ] && [ -z "$RESTORED_VOLUME_ID" ] && [ -z "$RESTORED_DEVICE" ] && [ -z "$DATA_DEVICE" ]; then
    if [ $cleanup_errors -eq 0 ]; then
      log_info "All test resources cleaned up successfully"
      return 0
    fi
  fi

  # Report remaining issues
  if [ -n "$DATA_DEVICE" ]; then
    log_error "Original data volume mount status at $MOUNT_POINT not confirmed cleared (device: $DATA_DEVICE)"
    echo "  NOTE: This volume belongs to lab infrastructure - DO NOT detach or delete"
  fi

  log_error "Cleanup completed with $cleanup_errors error(s)"
  if [ -n "$SNAPSHOT_ID" ]; then
    echo "  Remaining snapshot: $SNAPSHOT_ID"
  fi
  if [ -n "$RESTORED_VOLUME_ID" ]; then
    echo "  Remaining restored volume: $RESTORED_VOLUME_ID"
  fi
  if [ -n "$RESTORED_DEVICE" ]; then
    echo "  Restored volume mount not confirmed cleared: $RESTORED_MOUNT (device: $RESTORED_DEVICE)"
  fi
  if [ -n "$DATA_DEVICE" ]; then
    echo "  Original data volume mount not confirmed cleared: $MOUNT_POINT (device: $DATA_DEVICE)"
  fi
  return 1
}

# -----------------------------------------------------------------------------
# Main
# -----------------------------------------------------------------------------

main() {
  echo "============================================"
  echo "EBS Backup & Restore Demo"
  echo "============================================"
  echo "Instance: $INSTANCE_ID"
  echo "Volume:   $VOLUME_ID"
  echo "Region:   $REGION"
  echo "Started:  $(timestamp)"
  echo "============================================"

  validate_inputs

  # Run steps, tracking failures without letting set -e terminate early
  # This ensures cleanup is always offered even after failures

  if ! step1_prepare_data; then
    DEMO_FAILED=true
  fi

  if [ "$DEMO_FAILED" = false ]; then
    if ! step2_create_snapshot; then
      DEMO_FAILED=true
    fi
  fi

  if [ "$DEMO_FAILED" = false ]; then
    if ! step3_simulate_disaster; then
      DEMO_FAILED=true
    fi
  fi

  # Only proceed with recovery steps if disaster simulation succeeded
  if [ "$DEMO_FAILED" = false ]; then
    if ! step4_restore_from_snapshot; then
      DEMO_FAILED=true
    fi
  fi

  if [ "$DEMO_FAILED" = false ]; then
    if ! step5_verify_recovery; then
      DEMO_FAILED=true
    fi
  fi

  print_summary

  echo ""
  if [ "$DEMO_FAILED" = true ]; then
    log_error "Demo completed with failures"
  fi

  echo ""
  read -r -p "Clean up test resources (snapshot and restored volume)? (y/N): " cleanup_response
  if [[ "$cleanup_response" =~ ^[Yy]$ ]]; then
    if ! cleanup_resources; then
      log_error "Cleanup failed - some resources remain"
      print_cleanup_commands
      exit 1
    fi
  else
    print_cleanup_commands
  fi

  if [ "$DEMO_FAILED" = true ]; then
    exit 1
  fi
}

main "$@"
