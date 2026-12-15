# Project 5: Backup and Disaster Recovery

## Overview

This project demonstrates two practical disaster recovery scenarios:

1. **EBS Snapshot & Recovery**: Create test data, snapshot, simulate data loss, restore from snapshot, verify integrity.
2. **S3 Versioning & Recovery**: Create object versions, simulate deletion, recover previous versions, verify integrity.

Both scenarios include SHA256 checksum verification and RPO/RTO measurement.

## Architecture

```mermaid
flowchart TB
    workstation["Workstation<br/>AWS CLI + Terraform + jq"]

    subgraph region["AWS Region: us-east-1"]
        subgraph vpc["Default VPC: 172.31.0.0/16"]
            subgraph subnet["Public subnet: us-east-1a"]
                ec2["EC2: t4g.micro<br/>Amazon Linux 2023 ARM64<br/>SSM Agent"]
                root["Encrypted root volume<br/>8 GiB gp3"]
                data["Encrypted data volume<br/>8 GiB gp3<br/>mounted at /mnt/data"]
                sg["Security Group<br/>No inbound rules<br/>HTTPS egress (TCP 443)"]
                role["IAM instance role<br/>AmazonSSMManagedInstanceCore"]
                ec2 --- root
                ec2 --- data
                ec2 --- sg
                ec2 --- role
            end
        end

        snapshot["EBS Snapshot<br/>(regional service)"]
        restored["Restored EBS volume<br/>(created from snapshot)"]
        bucket["S3 bucket<br/>Versioning enabled<br/>SSE-S3 (AES256)<br/>Public access blocked<br/>TLS required<br/>7-day noncurrent version lifecycle"]
        data -->|"Snapshot created with AWS CLI"| snapshot
        snapshot -->|"Create volume from snapshot"| restored
    end

    workstation -->|"SSM Session Manager"| ec2
    workstation -->|"AWS CLI: snapshot and volume operations"| snapshot
    workstation -->|"AWS CLI over HTTPS"| bucket
```

## Cost Analysis

> ⚠️ **Important**: Verify your AWS account's Free Tier eligibility before deploying. The following are potential costs if resources are NOT covered by Free Tier.

| Component | Potential Cost | Notes |
|-----------|---------------|-------|
| EC2 t4g.micro | ~$0.0084/hour | Verify Free Tier eligibility |
| Public IPv4 | ~$0.005/hour | May not be covered by Free Tier |
| EBS gp3 (16 GiB total) | ~$1.28/month | Root + data volumes |
| EBS Snapshots | ~$0.05/GB-month | Delete after testing |
| S3 Standard | ~$0.023/GB-month | Minimal for test data |
| SSM Session Manager | Free | No additional cost |

**Recommendation**: Deploy resources only during active testing and destroy immediately after.

## Prerequisites

- AWS CLI configured with appropriate credentials
- Terraform >= 1.8.0
- `jq` installed (for S3 script): `brew install jq`
- `nvme-cli` installed on EC2 (included in user data)

## Deployment

Deploy and test **one scenario at a time** to keep costs and Terraform state easy to manage. The examples below use `us-east-1`.

### 1. Initialize Terraform

```bash
cd projects/05-backup-disaster-recovery
terraform init
```

### 2. Configure Variables

```bash
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars and set the required company_name and company_code values.
```

Keep `terraform.tfvars` local. Do not commit it; commit `terraform.tfvars.example` instead.

### 3. Deploy the EBS scenario

Create and inspect a saved plan before applying it:

```bash
terraform plan \
  -var-file="terraform.tfvars" \
  -var="enable_ec2=true" \
  -var="enable_s3=false" \
  -out="/tmp/project5-ebs.tfplan"

terraform show -no-color "/tmp/project5-ebs.tfplan"
terraform apply "/tmp/project5-ebs.tfplan"
```

### 4. Deploy the S3 scenario

After the EBS scenario has been tested and destroyed, create a **new** S3 plan against the current Terraform state:

```bash
terraform plan \
  -var-file="terraform.tfvars" \
  -var="enable_ec2=false" \
  -var="enable_s3=true" \
  -out="/tmp/project5-s3.tfplan"

terraform show -no-color "/tmp/project5-s3.tfplan"
terraform apply "/tmp/project5-s3.tfplan"
```

Do not reuse a saved plan after the Terraform state has changed. Always generate a new plan for the current state.

### 5. Review Outputs

```bash
terraform output
```

The outputs include the instance and volume IDs for EBS, or the bucket name and useful AWS CLI commands for S3, depending on the enabled scenario.

## EBS Backup & Recovery Demo

### Overview

1. Create test data with checksum
2. Sync filesystem and create EBS snapshot
3. Simulate data loss (delete test file)
4. Create new volume from snapshot
5. Attach, mount, and verify checksum

### Running the Demo

```bash
# Make script executable
chmod +x scripts/ebs-backup-restore.sh

# Get instance and volume IDs from Terraform output
INSTANCE_ID=$(terraform output -raw instance_id)
VOLUME_ID=$(terraform output -raw data_volume_id)

# Run the demo
./scripts/ebs-backup-restore.sh "$INSTANCE_ID" "$VOLUME_ID" us-east-1
```

### Manual Steps (Alternative)

The automated script is preferred. The following runbook describes the same flow manually. Commands marked **ON EC2** run inside an SSM Session Manager session; commands marked **ON WORKSTATION** run on your local machine.

```bash
# ON WORKSTATION: get the Terraform outputs
INSTANCE_ID=$(terraform output -raw instance_id)
VOLUME_ID=$(terraform output -raw data_volume_id)

aws ssm start-session --target "$INSTANCE_ID" --region us-east-1
```

```bash
# ON EC2: identify the data volume by its EBS volume ID, not by device order
lsblk
sudo nvme list

VOLUME_ID="vol-xxxxxxxxxxxxxxxxx"
EXPECTED_SERIAL=$(printf '%s' "$VOLUME_ID" | tr -d '-')
DATA_DEV=""

for dev in /dev/nvme*n1; do
  [ -b "$dev" ] || continue
  if sudo nvme id-ctrl "$dev" 2>/dev/null | grep -Fqi "$EXPECTED_SERIAL"; then
    DATA_DEV="$dev"
    break
  fi
done

if [ -z "$DATA_DEV" ]; then
  echo "Data volume not found. Stop."
  exit 1
fi

echo "Verified data device: $DATA_DEV"

# Confirm /mnt/data is not already mounted. Any existing mount is a reason to stop.
MOUNT_SOURCE=$(findmnt -n -o SOURCE --mountpoint /mnt/data 2>/dev/null || true)
if [ -n "$MOUNT_SOURCE" ]; then
  echo "/mnt/data is already mounted from $MOUNT_SOURCE. Stop; do not unmount it."
  exit 1
fi

# Check the filesystem before considering any format operation.
if FSTYPE=$(sudo blkid -o value -s TYPE "$DATA_DEV"); then
  echo "Existing filesystem: $FSTYPE"
else
  BLKID_STATUS=$?
  if [ "$BLKID_STATUS" -ne 2 ]; then
    echo "Could not reliably determine filesystem type (blkid exit $BLKID_STATUS). Stop."
    exit 1
  fi

  echo "No filesystem found on the verified data volume."
  echo "Formatting permanently erases this volume. Continue only after verifying the"
  echo "NVMe serial above matches the Terraform data_volume_id and the volume is intended"
  echo "to be initialized for this demo."
  read -r -p "Type FORMAT to create a new XFS filesystem: " CONFIRM
  if [ "$CONFIRM" != "FORMAT" ]; then
    echo "Formatting cancelled."
    exit 1
  fi
  sudo mkfs.xfs "$DATA_DEV"
fi

sudo mkdir -p /mnt/data
sudo mount "$DATA_DEV" /mnt/data

# Create the same test filename used by the automated script.
sudo dd if=/dev/urandom of=/mnt/data/test-data.bin bs=1M count=50 status=none
sudo sha256sum /mnt/data/test-data.bin | sudo tee /tmp/original-checksum.txt
sudo sync
sudo sync -f /mnt/data
```

```bash
# ON WORKSTATION: create and wait for the snapshot
aws ec2 create-snapshot \
  --volume-id "$VOLUME_ID" \
  --description "Backup test" \
  --tag-specifications 'ResourceType=snapshot,Tags=[{Key=Purpose,Value=backup-testing}]' \
  --region us-east-1

# Note the returned SnapshotId, then:
aws ec2 wait snapshot-completed --snapshot-ids snap-xxxxxxxxxxxxxxxxx --region us-east-1

# ON WORKSTATION: simulate data loss on EC2
aws ssm start-session --target "$INSTANCE_ID" --region us-east-1
```

```bash
# ON EC2: simulate deletion
sudo rm -f /mnt/data/test-data.bin
sync
exit
```

```bash
# ON WORKSTATION: create a restored volume in the same AZ as the instance
aws ec2 create-volume \
  --snapshot-id snap-xxxxxxxxxxxxxxxxx \
  --availability-zone us-east-1a \
  --volume-type gp3 \
  --tag-specifications 'ResourceType=volume,Tags=[{Key=Purpose,Value=backup-testing}]' \
  --region us-east-1

# Note the returned VolumeId, then wait until it is available:
aws ec2 wait volume-available \
  --volume-ids vol-restored-xxxxxxxxxxxxxxxxx \
  --region us-east-1

# Attach it and wait until the attachment is active:
aws ec2 attach-volume \
  --volume-id vol-restored-xxxxxxxxxxxxxxxxx \
  --instance-id "$INSTANCE_ID" \
  --device /dev/sdg \
  --region us-east-1

aws ec2 wait volume-in-use \
  --volume-ids vol-restored-xxxxxxxxxxxxxxxxx \
  --region us-east-1

aws ssm start-session --target "$INSTANCE_ID" --region us-east-1
```

#### Mounting and verifying the restored volume

Run inside the SSM session. The restored volume is a copy of the original and therefore has the same filesystem UUID.

```bash
# ON EC2: identify the restored volume by its EBS volume ID
RESTORED_VOLUME_ID="vol-restored-xxxxxxxxxxxxxxxxx"
RESTORED_SERIAL=$(printf '%s' "$RESTORED_VOLUME_ID" | tr -d '-')
RESTORED_DEV=""

for dev in /dev/nvme*n1; do
  [ -b "$dev" ] || continue
  if sudo nvme id-ctrl "$dev" 2>/dev/null | grep -Fqi "$RESTORED_SERIAL"; then
    RESTORED_DEV="$dev"
    break
  fi
done

if [ -z "$RESTORED_DEV" ]; then
  echo "Restored volume not found. Stop."
  exit 1
fi

# Do not mount over an existing filesystem.
MOUNT_SOURCE=$(findmnt -n -o SOURCE --mountpoint /mnt/restored 2>/dev/null || true)
if [ -n "$MOUNT_SOURCE" ]; then
  echo "/mnt/restored is already mounted from $MOUNT_SOURCE. Stop."
  exit 1
fi

# Require a known filesystem type before mounting.
if ! FSTYPE=$(sudo blkid -o value -s TYPE "$RESTORED_DEV"); then
  echo "Cannot identify the restored filesystem. Stop; do not format it."
  exit 1
fi

sudo mkdir -p /mnt/restored
case "$FSTYPE" in
  xfs)  sudo mount -o ro,nouuid "$RESTORED_DEV" /mnt/restored ;;
  ext4) sudo mount -o ro "$RESTORED_DEV" /mnt/restored ;;
  *)    echo "Unsupported filesystem '$FSTYPE'. Do not mount."; exit 1 ;;
esac

sha256sum /mnt/restored/test-data.bin
cat /tmp/original-checksum.txt
```

**Warning about `nouuid`:** use it only for XFS. The restored XFS copy has the same UUID as the original filesystem. `nouuid` skips the duplicate-UUID check for this read-only verification mount. Do not use it with ext4 or use it as a general mount option.

### EBS Cleanup

Only unmount a filesystem after verifying that its mount source is the device belonging to this demo.

```bash
# ON EC2: inspect the source before unmounting the restored volume
findmnt -n -o SOURCE --mountpoint /mnt/restored
# Unmount ONLY if the output exactly matches $RESTORED_DEV.
sudo umount /mnt/restored

# ON WORKSTATION: detach and delete the restored volume only after unmount is confirmed
aws ec2 detach-volume --volume-id vol-restored-xxxxxxxxxxxxxxxxx --region us-east-1
aws ec2 wait volume-available --volume-ids vol-restored-xxxxxxxxxxxxxxxxx --region us-east-1
aws ec2 delete-volume --volume-id vol-restored-xxxxxxxxxxxxxxxxx --region us-east-1

# Delete the snapshot
aws ec2 delete-snapshot --snapshot-id snap-xxxxxxxxxxxxxxxxx --region us-east-1
```

The original data volume (`$VOLUME_ID`) belongs to the lab infrastructure. Never detach or delete it during script cleanup. If it is mounted at `/mnt/data`, unmount it only after `findmnt -n -o SOURCE --mountpoint /mnt/data` confirms the expected device.

## S3 Versioning & Recovery Demo

### Overview

1. Create original object (Version 1) with checksum
2. Overwrite with new content (Version 2)
3. Delete object (creates delete marker)
4. List all versions
5. Recover Version 1 and verify checksum
6. Restore Version 1 as current

### Running the Demo

```bash
# Make script executable
chmod +x scripts/s3-versioning-restore.sh

# Get bucket name from Terraform output
BUCKET=$(terraform output -raw s3_bucket_name)

# Run the demo
./scripts/s3-versioning-restore.sh "$BUCKET" us-east-1
```

### Manual Steps (Alternative)

```bash
BUCKET=$(terraform output -raw s3_bucket_name)
TEST_KEY="manual-test/document.txt"

# 1. Create Version 1
echo "Version 1 - Original" | aws s3 cp - "s3://$BUCKET/$TEST_KEY"

# 2. Get Version 1 ID
V1=$(aws s3api list-object-versions --bucket $BUCKET --prefix $TEST_KEY \
  --query 'Versions[0].VersionId' --output text)
echo "Version 1 ID: $V1"

# 3. Overwrite (creates Version 2)
echo "Version 2 - Updated" | aws s3 cp - "s3://$BUCKET/$TEST_KEY"

# 4. Delete (creates delete marker)
aws s3 rm "s3://$BUCKET/$TEST_KEY"

# 5. List all versions
aws s3api list-object-versions --bucket $BUCKET --prefix $TEST_KEY

# 6. Recover Version 1
aws s3api get-object --bucket $BUCKET --key $TEST_KEY \
  --version-id $V1 /tmp/recovered.txt
cat /tmp/recovered.txt

# 7. Restore as current
aws s3api copy-object --bucket $BUCKET \
  --copy-source "$BUCKET/$TEST_KEY?versionId=$V1" \
  --key $TEST_KEY

# 8. Verify
aws s3 cp "s3://$BUCKET/$TEST_KEY" -
```

### Cleanup

Each run of the script writes under its own prefix, `dr-test-<YYYYMMDD-HHMMSS>-<run id>/`. The run
ID is random, so two runs that start in the same second still get different prefixes. The script
prints the prefix at the start and at the end.

**Cleaning the current run.** Answer `y` at the final prompt. The script deletes every version and
delete marker under that run's prefix only (with pagination) and then checks that none remain.

**Cleaning a previous run.** Running the script again does NOT clean the prefix of an earlier run.
It creates a new prefix. If you answered `N`, or the script was interrupted, clean the old prefix
by hand with the steps below.

The bucket has versioning enabled, so a normal delete (`aws s3 rm`) only adds a delete marker.
The earlier versions remain until each one is deleted by its version ID. The lifecycle rule that
expires non-current versions after 7 days is a safety net, not a replacement for cleanup.

```bash
BUCKET=$(terraform output -raw s3_bucket_name)

# 1. List the demo prefixes in the bucket. Only "dr-test-..." prefixes (script runs) and
#    "manual-test/" (the manual steps above) belong to this demo. Anything else is not yours to delete.
aws s3api list-object-versions --bucket "$BUCKET" --prefix "dr-test-" --delimiter "/" \
  --query 'CommonPrefixes[].Prefix' --output text --region us-east-1

# 2. Choose ONE prefix and inspect what it contains before deleting anything.
#    The prefix must end with "/".
RUN_PREFIX="dr-test-20260101-120000-AbCdEfGh/"
aws s3api list-object-versions --bucket "$BUCKET" --prefix "$RUN_PREFIX" --region us-east-1 \
  --output json | jq -r '
    ((.Versions // [])      | .[] | "version        \(.Key) \(.VersionId)"),
    ((.DeleteMarkers // []) | .[] | "delete-marker  \(.Key) \(.VersionId)")'

# 3. Delete every version and delete marker under that prefix (permanent).
#    The case guard refuses anything that is not a demo prefix.
case "$RUN_PREFIX" in
  dr-test-[0-9]*/|manual-test/)
    aws s3api list-object-versions --bucket "$BUCKET" --prefix "$RUN_PREFIX" --region us-east-1 \
      --output json \
      | jq -r '((.Versions // []) + (.DeleteMarkers // []))[] | [.Key, .VersionId] | @tsv' \
      | while IFS=$'\t' read -r key version_id; do
          aws s3api delete-object --bucket "$BUCKET" --key "$key" \
            --version-id "$version_id" --region us-east-1
        done
    ;;
  *)
    echo "Refusing: '$RUN_PREFIX' is not a demo prefix ending in '/'" >&2
    ;;
esac

# 4. Verify that nothing is left under the prefix (should print 0)
aws s3api list-object-versions --bucket "$BUCKET" --prefix "$RUN_PREFIX" --region us-east-1 \
  --output json | jq '((.Versions // []) + (.DeleteMarkers // [])) | length'
```

Do not empty the bucket with `aws s3 rm --recursive` or remove it with `aws s3 rb --force`. They
do not remove old versions and can touch data that is not part of the demo. `force_destroy` is
intentionally left disabled on the bucket.

## Demonstration Results

The following values were recorded during the successful test runs on **15 December 2026**. They are results from this lab execution, not service-level guarantees or production objectives.

| Scenario | Verification | Measured result |
|----------|--------------|-----------------|
| EBS Snapshot & Recovery | Original and restored file SHA256 matched | **Success** |
| EBS Snapshot & Recovery | RPO measurement | **38 seconds** |
| EBS Snapshot & Recovery | RTO to verified recovery | **38 seconds** |
| S3 Versioning & Recovery | Version 1 recovered using its `VersionId`; SHA256 matched | **Success** |
| S3 Versioning & Recovery | RTO to restored and verified current version | **4 seconds** |
| S3 Versioning & Recovery | Numeric RPO | **Not reported as a single value by the script**; restoring Version 1 intentionally discarded the Version 2 update. |

For the EBS run, the script created a 50 MiB test file on an XFS-formatted 8 GiB gp3 data volume, created and completed a snapshot, simulated deletion, restored a new volume, mounted it read-only with `ro,nouuid`, and verified the checksum.

For the S3 run, the script created Version 1 and Version 2, generated a delete marker, recovered Version 1 by `VersionId`, copied it back as the current version, and verified the checksum. The test prefix was then cleaned, including all versions and delete markers.

Both scenarios completed their cleanup successfully. The temporary EBS infrastructure and S3 bucket were subsequently destroyed.

> **Interpretation:** the measured RPO/RTO values describe these particular experiments. They should not be presented as guaranteed recovery objectives for a production environment.

## Design Scope

- The project demonstrates two native AWS recovery mechanisms: EBS snapshots and S3 object versioning.
- **AWS Backup is intentionally out of scope.** The goal is to exercise the underlying EBS and S3 recovery workflows directly using AWS CLI and Terraform.
- EBS and S3 scenarios are deployed separately to limit resource overlap and control lab costs.
- The EC2 instance uses SSM Session Manager; no inbound SSH rule is configured.
- The EC2 role is limited to SSM connectivity. EBS snapshot/volume operations and S3 object-version operations are performed from the workstation identity.

## RPO/RTO Definitions

| Term | Definition | This Project |
|------|------------|--------------|
| **RPO** (Recovery Point Objective) | Maximum acceptable data loss, expressed as time between the last recoverable point and the incident | EBS script: seconds between the last recoverable state and the simulated incident (see below). |
| **RTO** (Recovery Time Objective) | Maximum acceptable time to restore service/data after an incident | Measured in this lab from the incident timestamp to verified recovery. |

**How the EBS script measures RPO.** The script records two timestamps and reports their difference:

1. `last_recoverable_state`: recorded after `sync` and, when `fsfreeze` is available, after the
   filesystem is frozen. It is recorded immediately before the snapshot is requested.
2. `incident_time`: recorded when the disaster is simulated, immediately before the test file is deleted.

`RPO = incident_time - last_recoverable_state`

This is the result of one experiment. The script waits for the snapshot to complete between the two
timestamps, so the number mostly reflects how long that wait takes. It says nothing about how often a production system should take backups. In production,
the worst-case RPO is set by the backup schedule (for example, hourly snapshots allow up to about
one hour of data loss), not by this number.

**Important Notes:**
- RPO is NOT the snapshot creation time
- S3 versioning does NOT guarantee "zero RPO" — it preserves versions, but restoring to V1 loses V2 changes
- Actual RPO/RTO in production depend on backup policies and procedures

## Terraform Files

| File | Purpose |
|------|---------|
| `versions.tf` | Terraform and provider version constraints |
| `providers.tf` | AWS provider configuration with default tags |
| `variables.tf` | Input variables with validation |
| `locals.tf` | Local values and data sources |
| `iam.tf` | IAM role using shared module (SSM only) |
| `security-groups.tf` | Security group with egress-only rules |
| `ec2.tf` | EC2 instance and EBS data volume |
| `s3.tf` | S3 bucket using shared module + lifecycle |
| `outputs.tf` | Useful outputs including CLI commands |
| `terraform.tfvars.example` | Example configuration (safe to commit) |
| `.terraform.lock.hcl` | Provider dependency lock file (commit this file) |
| `scripts/` | EBS and S3 backup/recovery demonstrations |
| `evidence/screenshots/` | Evidence captured during the EBS and S3 test runs (if added to the repository) |

## Security

- **No SSH**: Access exclusively via SSM Session Manager
- **No inbound rules**: Security group allows only HTTPS egress
- **IMDSv2 required**: Instance metadata service hardened
- **Encrypted volumes**: All EBS volumes use encryption
- **Encrypted S3**: Server-side encryption with AES-256
- **TLS required**: S3 bucket policy denies non-HTTPS requests
- **Versioning is not immutability**: a principal with permission to permanently delete object versions can remove recovery points; protect those permissions in production.
- **Minimal IAM**: EC2 role has only SSM permissions; EBS/S3 operations run from workstation

## Destroy Resources

Destroy the scenarios separately, using the same feature flags that were used to deploy each one. Before destroying EBS, delete the snapshot and restored volume created by the EBS demo script. Before destroying S3, remove all object versions and delete markers; the bucket has `force_destroy = false`.

### Destroy the EBS scenario

```bash
terraform plan -destroy \
  -var-file="terraform.tfvars" \
  -var="enable_ec2=true" \
  -var="enable_s3=false" \
  -out="/tmp/project5-ebs-destroy.tfplan"

terraform show -no-color "/tmp/project5-ebs-destroy.tfplan"
terraform apply "/tmp/project5-ebs-destroy.tfplan"
```

### Destroy the S3 scenario

First verify that no object versions or delete markers remain and that no incomplete multipart uploads remain. Then:

```bash
terraform plan -destroy \
  -var-file="terraform.tfvars" \
  -var="enable_ec2=false" \
  -var="enable_s3=true" \
  -out="/tmp/project5-s3-destroy.tfplan"

terraform show -no-color "/tmp/project5-s3-destroy.tfplan"
terraform apply "/tmp/project5-s3-destroy.tfplan"
```

Do not reuse a saved destroy plan after the Terraform state changes. Generate a new plan against the current state before each destruction.

## Troubleshooting

### SSM Connection Fails

1. Verify instance is running: `aws ec2 describe-instances --instance-ids $INSTANCE_ID`
2. Check SSM agent: Wait 2-3 minutes after instance launch
3. Verify IAM role: Instance must have `AmazonSSMManagedInstanceCore` policy
4. Check security group: Must allow HTTPS egress (443)

### Cannot Find NVMe Device

```bash
# On EC2: List all NVMe devices
lsblk
nvme list

# Find device by volume ID serial number
for dev in /dev/nvme*n1; do
  echo "$dev: $(nvme id-ctrl $dev 2>/dev/null | grep sn)"
done
```

### S3 Version Deletion Fails

Ensure `jq` is installed. Your workstation identity needs `s3:ListBucketVersions` to list versions
and `s3:DeleteObjectVersion` to delete a specific version; `s3:DeleteObject` alone only creates
delete markers.

## Evidence

<details>
<summary><strong>EBS Backup & Disaster Recovery</strong></summary>

### Infrastructure

![EC2](evidence/screenshots/ebs/01-ec2.png)

![EBS](evidence/screenshots/ebs/02-ebs.png)

![Security Group Inbound](evidence/screenshots/ebs/03-security-group-inbound.png)

![Security Group Outbound](evidence/screenshots/ebs/04-security-group-outbound.png)

![IAM Role](evidence/screenshots/ebs/05-iam.png)

### Backup and Recovery

![EBS Recovery Evidence 1](evidence/screenshots/ebs/6_1-recovery-results.png)

![EBS Recovery Evidence 2](evidence/screenshots/ebs/6_2-recovery-results.png)

![EBS Recovery Evidence 3](evidence/screenshots/ebs/6_3-recovery-results.png)

![EBS Recovery Evidence 4](evidence/screenshots/ebs/6_4-recovery-results.png)

![EBS Recovery Evidence 5](evidence/screenshots/ebs/6_5-recovery-results.png)

</details>

<details>
<summary><strong>S3 Versioning & Recovery</strong></summary>

### Recovery Demonstration

![Versioning Test](evidence/screenshots/s3/01-versioning-test.png)

![Recovery Results](evidence/screenshots/s3/02-recovery-results.png)

### Bucket Security Configuration

![Versioning](evidence/screenshots/s3/03-versioning.png)

![Public Access Block](evidence/screenshots/s3/04-public-access.png)

![Lifecycle](evidence/screenshots/s3/05-lifecycle.png)

</details>