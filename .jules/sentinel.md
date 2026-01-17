## Sentinel Journal

## 2024-05-24 - PII Leakage in ReviewQueue
**Vulnerability:** The `ReviewQueue` database table, used for manual review of data anomalies, was storing full Personally Identifiable Information (PII) such as `user_id`, `notes`, and `user` fields. While logs were sanitized, the persistent database storage was not.
**Learning:** Sanitization logic often exists only at the "presentation" layer (logs/UI) but is missed in "debug" or "audit" storage layers which are often treated as trusted but shouldn't contain sensitive data unnecessarily.
**Prevention:** Ensure that any data persistency mechanism (audit logs, review queues, error dumps) passes through the same or stricter sanitization filters as the logging output.

## 2024-05-25 - Missing Input Length Validation
**Vulnerability:** The data pipeline's `Transformer` class lacked length validation for string fields like `user_id`, `name`, `category`, and `outcome`. While `notes` was validated, other fields could accept excessively large strings, posing a Denial of Service (DoS) or database bloat risk.
**Learning:** Partial validation (validating one field but not others) can create a false sense of security. Attackers often probe all input vectors, not just the "obvious" user-facing text fields like comments/notes.
**Prevention:** Apply a "validate all inputs" policy. Every field entering the system should have constraints (type, length, format) defined and enforced at the earliest possible entry point.
