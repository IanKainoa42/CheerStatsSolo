## Sentinel Journal

## 2024-05-24 - PII Leakage in ReviewQueue
**Vulnerability:** The `ReviewQueue` database table, used for manual review of data anomalies, was storing full Personally Identifiable Information (PII) such as `user_id`, `notes`, and `user` fields. While logs were sanitized, the persistent database storage was not.
**Learning:** Sanitization logic often exists only at the "presentation" layer (logs/UI) but is missed in "debug" or "audit" storage layers which are often treated as trusted but shouldn't contain sensitive data unnecessarily.
**Prevention:** Ensure that any data persistency mechanism (audit logs, review queues, error dumps) passes through the same or stricter sanitization filters as the logging output.
