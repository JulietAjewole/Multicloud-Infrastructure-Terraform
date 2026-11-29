# GCP Logging and Deployment Gate

## Cloud Storage logging

The monitoring module configures the application log bucket to:

- Keep object versioning enabled.
- Enforce uniform bucket-level access and public access prevention.
- Send Cloud Storage usage logs to a separate, same-region access-log bucket.
- Retain application log objects for a minimum of 30 days using a locked bucket retention policy.

The access-log destination bucket has versioning enabled and deletes live and noncurrent access-log objects after 30 days. It does not log its own access events, avoiding recursive log delivery. Cloud Storage's log delivery group receives only `roles/storage.objectCreator` on that destination bucket.

## Cloud SQL logging

Cloud SQL uses the latest PostgreSQL major version accepted by the current security scan (PostgreSQL 18). It requires encrypted connections with trusted client certificates, enables connection, disconnection, checkpoint, lock-wait, and duration logging, logs failed statements at `ERROR` severity, and limits statement and pgAudit logging to DDL. It does not log all SQL statements, reducing exposure of sensitive query literals and unnecessary log volume while still providing useful diagnostics. The VM template blocks project-wide SSH keys.

## Required review before any GCP apply

**Do not apply the GCP configuration until the owner confirms the retention policy.** Before deployment, verify that:

1. The application log bucket's 30-day locked retention period and the access-log bucket's 30-day lifecycle deletion match the actual compliance and operational requirements.
2. The application log bucket is intended for GCE application logs and Cloud Storage access logs.
3. The owner understands that locking a Cloud Storage retention policy is irreversible. Retained objects cannot be deleted before expiry, and the locked policy cannot be shortened or removed.
4. Versioning and the separate access-log bucket's storage and lifecycle behavior are acceptable.
5. Cloud SQL client certificates will be provisioned securely for any clients before they need to connect.
6. After creating the application database, enable the pgAudit extension in it (`CREATE EXTENSION pgaudit;`) so the configured audit flags produce audit records.

Cloud Storage usage-log delivery is billable and Google notes that delivery timeliness and completeness are not guaranteed. Review [Cloud Storage access logs](https://cloud.google.com/storage/docs/access-logs) before choosing them as an audit or compliance record.

The GCP configuration has not been applied. This gate must be cleared before the first deployment.
