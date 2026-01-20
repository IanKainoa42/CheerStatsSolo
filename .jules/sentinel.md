## 2024-05-22 - [Data Ingestion Input Length Validation]
**Vulnerability:** The Python data pipeline accepted unlimited string lengths for `name`, `user_id`, `category`, and `outcome`, potentially leading to Denial of Service (DoS) via database bloat or memory exhaustion.
**Learning:** Normalization logic (e.g., mapping categories to a whitelist) can serve as an implicit security layer. In this case, `Transformer.normalize` mapped unknown categories to "Other", inadvertently protecting the `category` field from length attacks before explicit validation was even reached.
**Prevention:** Explicitly validate input lengths for all string fields at the earliest entry point (validation layer), even if downstream steps seem to handle them. Trust but verify.

## 2024-05-23 - [Centralized Log Redaction]
**Vulnerability:** Audit logs and error messages were susceptible to leaking sensitive data (API keys, PII) when exceptions occurred during ingestion.
**Learning:** Standard exception logging (`str(e)`) captures raw error messages which often contain the sensitive input that caused the error.
**Prevention:** Implement a centralized `redact_text` utility and wrap all untrusted string inputs in logging calls (especially exception messages and external source data) to strip secrets before they hit the disk.
