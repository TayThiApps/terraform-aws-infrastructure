# Project 3: Static Website Hosting

## Overview

This project deploys a secure static website infrastructure using Amazon S3 and Amazon CloudFront with Origin Access Control (OAC). The architecture serves content exclusively through CloudFront, keeping the S3 bucket private and inaccessible directly from the internet.

**Architecture:** Browser → CloudFront (HTTPS) → Origin Access Control → Private S3 Bucket

## Architecture Diagram

```mermaid
flowchart LR
    subgraph Internet
        Browser[Browser]
    end

    subgraph AWS["AWS Global"]
        subgraph CloudFront["CloudFront Edge"]
            CF[CloudFront Distribution<br/>HTTPS only<br/>Default certificate]
            OAC[Origin Access Control<br/>SigV4 signing]
        end

        subgraph S3["S3 us-east-1"]
            Bucket[Private S3 Bucket<br/>Block Public Access<br/>SSE-S3 Encryption<br/>Versioning Enabled]
        end
    end

    Browser -->|HTTPS| CF
    CF --> OAC
    OAC -->|Signed Request| Bucket
```

## Features

### Security
- **Private S3 bucket:** All public access blocked
- **Origin Access Control:** CloudFront uses SigV4 to sign requests to S3
- **HTTPS enforcement:** HTTP requests redirected to HTTPS
- **TLS-only S3 access:** Bucket policy denies insecure transport
- **BucketOwnerEnforced:** ACLs disabled, ownership enforced
- **SSE-S3 encryption:** Server-side encryption with AES-256

### Content Delivery
- **Global CDN:** CloudFront edge locations cache content
- **Default root object:** `index.html` served for root requests
- **Compression:** Automatic gzip/brotli compression enabled
- **IPv6:** Dual-stack enabled

## AWS Resources Created

| Resource | Type | Purpose |
|----------|------|---------|
| S3 Bucket | `aws_s3_bucket` | Private content storage |
| Public Access Block | `aws_s3_bucket_public_access_block` | Block all public access |
| Ownership Controls | `aws_s3_bucket_ownership_controls` | BucketOwnerEnforced |
| Versioning | `aws_s3_bucket_versioning` | Content version history |
| Encryption | `aws_s3_bucket_server_side_encryption_configuration` | SSE-S3 (AES-256) |
| Bucket Policy | `aws_s3_bucket_policy` | TLS enforcement + CloudFront access |
| Origin Access Control | `aws_cloudfront_origin_access_control` | Secure S3 access |
| CloudFront Distribution | `aws_cloudfront_distribution` | CDN and HTTPS termination |

## Cost Analysis

### AWS Account Plan Considerations

This project is designed to run within the AWS Free account plan, without upgrading to a Paid account plan.

AWS Free account plan eligibility and usage allowances differ from those of the Paid account plan. Only offers explicitly available to the Free account plan should be considered when estimating costs.

### Amazon S3

The website files are approximately 1.4 MB in total.

S3 charges may depend on:
- Storage consumed.
- PUT, GET and other requests.
- Data transfer and additional features.

No 12-month Free Tier allowance is assumed in this project's cost estimate. Actual eligibility and usage must be checked in the AWS Billing console.

### Amazon CloudFront

The distribution uses the default CloudFront certificate and PriceClass_100.

AWS publishes an Always Free allowance for CloudFront:
- 1 TB of data transfer out per month.
- 10 million HTTP/HTTPS requests per month.
- 2 million CloudFront Functions invocations per month.

Other usage types and services may have separate charges. Exceeding the published allowances may result in additional costs depending on the account plan and applicable credits.

### Cost Management and Safeguards

- Do not upgrade the AWS account to the Paid account plan.
- Verify Free account plan eligibility before deployment.
- Monitor actual usage and available credits in AWS Billing.
- Avoid optional services that introduce additional costs, such as AWS WAF and access logging.
- Deploy only after reviewing the Terraform plan and confirming that the resources are compatible with the account's restrictions.
- Destroy the infrastructure when it is no longer needed.

**Important:** This project does not guarantee a $0 cost. Actual costs depend on AWS account eligibility, usage, current pricing and applicable credits.

### Recommendations

1. **Monitor usage:** Set up AWS Budgets alerts for $0.01, $1, and $5 thresholds
2. **CloudFront caching:** Proper caching reduces S3 GET requests and costs
3. **Price Class 100:** Configuration uses only US/Canada/Europe edges (lowest cost)
4. **No logging:** Access logging disabled to avoid additional S3 storage costs

## Website Content

The website source is located in `taythi-forge/` and contains:

```
taythi-forge/
├── index.html          # Main HTML page
├── favicon.png         # Site favicon
├── robots.txt          # Search engine directives
└── assets/             # CSS, fonts, images
    ├── *.css           # Stylesheets
    ├── *.ttf           # Font files
    ├── *.jpg           # Images
    └── *.png           # Images
```

**Important:** Do not modify the website content. Upload only the contents of `taythi-forge/`.

## Deployment

### Prerequisites

- Terraform CLI 1.8.0 or later
- AWS CLI configured with credentials
- AWS account with verified service eligibility and available usage allowances.
### Infrastructure Deployment

1. **Navigate to project:**
   ```bash
   cd projects/03-static-website
   ```

2. **Create configuration:**
   ```bash
   cp terraform.tfvars.example terraform.tfvars
   # Edit terraform.tfvars with your values
   ```

3. **Initialize and plan:**
   ```bash
   terraform init
   terraform plan
   ```

4. **Review the plan carefully, then apply:**
   ```bash
   terraform apply
   ```

5. **Note the outputs:**
   ```bash
   terraform output website_url
   terraform output bucket_name
   ```


### Website Upload (Separate Step)

After infrastructure is created, upload website content using AWS CLI:

```bash
aws s3 sync taythi-forge/ s3://$(terraform output -raw bucket_name)/ \
  --delete \
  --exclude ".DS_Store"
```

AWS CLI automatically determines the content type for common file extensions.



### Invalidate CloudFront Cache (After Updates)

```bash
aws cloudfront create-invalidation \
  --distribution-id $(terraform output -raw cloudfront_distribution_id) \
  --paths "/*"
```

**Note:** First 1,000 invalidation paths per month are free.

## Validation

### 1. HTTPS Access
```bash
curl -I "$(terraform output -raw website_url)"
# Should return HTTP 200 with content-type: text/html
```

### 2. HTTP to HTTPS Redirect
```bash
curl -I "http://$(terraform output -raw cloudfront_domain_name)"
# Should return HTTP 301 redirect to HTTPS
```

### 3. Direct S3 Access Denied
```bash
curl -I "https://$(terraform output -raw bucket_regional_domain_name)/index.html"
# Should return HTTP 403 Forbidden
```

### 4. Default Root Object
```bash
curl -I "$(terraform output -raw website_url)/"
# Should serve index.html
```

## Validation Results

The infrastructure was successfully deployed and tested.

| Test | Expected Result | Actual Result |
|---|---|---|
| CloudFront HTTPS access | HTTP 200 | Passed |
| CloudFront cache | Cache HIT on repeated request | Passed |
| Anonymous direct S3 access | HTTP 403 Forbidden | Passed |
| Authenticated AWS CLI S3 access | Object successfully retrieved | Passed |

The authenticated S3 test used AWS CLI credentials. It does not indicate public access to the bucket.

Screenshots are available in the `screenshots/` directory.

## Security Considerations

### Implemented
- ✅ S3 bucket is private (all public access blocked)
- ✅ CloudFront OAC restricts S3 access to specific distribution
- ✅ HTTPS enforced (HTTP redirects to HTTPS)
- ✅ TLS required for S3 API calls
- ✅ Server-side encryption at rest
- ✅ Versioning for content recovery

### Not Implemented (Cost Optimization)
- ❌ AWS WAF (adds cost)
- ❌ Custom domain with ACM certificate (requires domain)
- ❌ Access logging (adds S3 storage cost)
- ❌ CloudFront Functions (not needed)
- ❌ Lambda@Edge (not needed)


## Cleanup

**Warning:** The following operations permanently delete website files and their stored versions.

### 1. Set the bucket name

```bash
BUCKET=$(terraform output -raw bucket_name)
```

### 2. Delete all object versions

```bash
aws s3api list-object-versions \
  --bucket "$BUCKET" \
  --query 'Versions[].{Key:Key,VersionId:VersionId}' \
  --output json
```

Review the returned objects before deleting them.

For this small project, delete the listed versions using:

```bash
aws s3api delete-objects \
  --bucket "$BUCKET" \
  --delete "$(aws s3api list-object-versions \
    --bucket "$BUCKET" \
    --query '{Objects: Versions[].{Key:Key,VersionId:VersionId}, Quiet: `false`}' \
    --output json)"
```

Only run the deletion command when the versions list is nonempty.

### 3. Delete remaining delete markers

List delete markers:

```bash
aws s3api list-object-versions \
  --bucket "$BUCKET" \
  --query 'DeleteMarkers[].{Key:Key,VersionId:VersionId}' \
  --output json
```

If any delete markers exist, delete them:

```bash
aws s3api delete-objects \
  --bucket "$BUCKET" \
  --delete "$(aws s3api list-object-versions \
    --bucket "$BUCKET" \
    --query '{Objects: DeleteMarkers[].{Key:Key,VersionId:VersionId}, Quiet: `false`}' \
    --output json)"
```

Do not run the deletion command if the list is empty.

### 4. Verify the bucket is empty

```bash
aws s3api list-object-versions \
  --bucket "$BUCKET" \
  --output json
```

Verify that no object versions or delete markers remain.

### 5. Destroy Terraform infrastructure

```bash
terraform destroy
```

Review the destruction plan before confirming.

**Note:** These commands are intended for the small demonstration bucket used in this project. Larger buckets with more than 1,000 versions or delete markers require batched deletion.


## Deployment Evidence

The `screenshots/` directory contains evidence collected during deployment and validation:

- `01-taythi-forge-cloudfront.png` — Website served through CloudFront.
- `02-cloudfront-distribution.png` — CloudFront distribution.
- `03-s3-bucket-configuration.png` — S3 configuration.
- - `04_1-s3-private-bucket-policy-oac.png`
- `04_2_-s3-private-bucket-policy-oac.png`
- `04_3-s3-private-bucket-policy-oac.png` — S3 permissions, bucket policy and OAC configuration.
- `04_4-s3-anonymous-access-denied.png` — Anonymous S3 access denied (HTTP 403).
- `05-cloudfront-https-200.png` — HTTPS response (HTTP 200).
- `06-cloudfront-cache-hit.png` — CloudFront cache HIT.

All infrastructure was destroyed after validation.


## Limitations

- No custom domain (uses CloudFront default `*.cloudfront.net`)
- No HTTPS certificate management (uses CloudFront default certificate)
- No access logging
- No geographic restrictions
- Single-page application routing not configured (no custom error pages)


---

**Project Status:** Successfully deployed, tested, documented and destroyed. Infrastructure resources were removed after validation. Website source code and deployment instructions remain available in this repository.
