## 2024-05-22 - [Data Ingestion Input Length Validation]
**Vulnerability:** The Python data pipeline accepted unlimited string lengths for `name`, `user_id`, `category`, and `outcome`, potentially leading to Denial of Service (DoS) via database bloat or memory exhaustion.
**Learning:** Normalization logic (e.g., mapping categories to a whitelist) can serve as an implicit security layer. In this case, `Transformer.normalize` mapped unknown categories to "Other", inadvertently protecting the `category` field from length attacks before explicit validation was even reached.
**Prevention:** Explicitly validate input lengths for all string fields at the earliest entry point (validation layer), even if downstream steps seem to handle them. Trust but verify.

## 2024-05-23 - [Centralized Log Redaction]
**Vulnerability:** Audit logs and error messages were susceptible to leaking sensitive data (API keys, PII) when exceptions occurred during ingestion.
**Learning:** Standard exception logging (`str(e)`) captures raw error messages which often contain the sensitive input that caused the error.
**Prevention:** Implement a centralized `redact_text` utility and wrap all untrusted string inputs in logging calls (especially exception messages and external source data) to strip secrets before they hit the disk.

## 2024-05-24 - [Formula Injection Prevention]
**Vulnerability:** User inputs (like `notes` or `name`) starting with `=`, `+`, `-`, or `@` could be interpreted as formulas by spreadsheet software if the data is exported to CSV/Excel, leading to potential command execution on the administrator's machine.
**Learning:** Even internal data pipelines must sanitize inputs if there is any possibility of the data being exported to user-facing formats like CSV or Excel. Defense in depth requires assuming data will leave the database.
**Prevention:** Implement a `sanitize_csv_injection` utility that prefixes dangerous start characters with a single quote `'`, and apply it to all free-text fields during the normalization phase.

## 2025-02-23 - [Expanded Secret Redaction Patterns]
**Vulnerability:** The existing redaction utility missed common secret patterns like `client_secret`, `auth_token`, `api_secret`, and `private_key`, potentially leaving them exposed in logs.
**Learning:** Regex-based redaction is brittle if the pattern list is not comprehensive. Common variations (e.g., `client_secret` vs `secret`) are easy to miss.
**Prevention:** Regularly audit redaction lists against industry-standard secret patterns and ensure test coverage for various key formats (snake_case, camelCase, etc.).

## 2025-02-23 - [Complex Header Redaction]
**Vulnerability:** Standard key-value regexes failed to redact `Authorization` tokens lacking a scheme (e.g., `Authorization: <token>`) and sensitive Cookies due to missing delimiter handling (semicolons vs. ampersands).
**Learning:** Security headers often deviate from standard "key=value" formats. `Authorization` headers require context-aware parsing (scheme preservation vs. raw token redaction), and Cookies use `;` delimiters which generic URL parsers miss.
**Prevention:** Use callback-based regex replacements for complex headers like `Authorization` to handle state (scheme presence), and explicitly include `;` as a delimiter in generic key-value matchers.

## 2025-05-30 - [CSV Injection Bypass & Unanticipated Fields]
**Vulnerability:** The CSV injection sanitizer (`startswith`) was bypassed by leading whitespace, and `Transformer` only sanitized a hardcoded list of columns, missing dynamic fields like `source_id`.
**Learning:** Security controls based on "known bad" lists (blacklist of chars, whitelist of columns) are often incomplete. Attackers can find variations (whitespace) or bypass scopes (new fields).
**Prevention:** Sanitize ALL potentially dangerous fields (e.g. all object columns) using broad selection, and ensure sanitizers handle obfuscation (strip whitespace).

## 2025-05-31 - [JSON Redaction Bypass via Escaped Quotes]
**Vulnerability:** The regex-based JSON redaction utility failed to handle escaped quotes correctly (e.g., `"key": "val\"suffix"`), causing it to terminate matching early and leak the suffix of the sensitive string.
**Learning:** Simple non-greedy regex matchers (e.g., `.*?`) are insufficient for parsing quoted strings that support escaping. Regex must explicitly account for escaped characters (e.g., `(?:[^"\\]|\\.)*`) to avoid premature termination.
**Prevention:** When sanitizing structured data formats like JSON or SQL with regex, always implement full string literal parsing logic (handling escapes) or use a proper parser instead of simple pattern matching.

## 2025-02-18 - Unanticipated Data Leakage in Data Pipeline
**Vulnerability:** The data transformation pipeline preserved all input columns, including unanticipated ones. This meant that if a malicious or sensitive field (e.g., `credit_card`) was injected into the source data, it would persist through the pipeline. If an unrelated validation error occurred, the entire row—including the sensitive field—would be logged to the database/audit logs, potentially bypassing field-specific redaction.
**Learning:** Normalization steps in data pipelines must act as a strict firewall. Merely renaming expected fields is insufficient; unexpected fields must be explicitly dropped.
**Prevention:** Implement strict schema validation (allow-listing) at the earliest possible stage of the pipeline (normalization). Use `df = df[df.columns.intersection(ALLOWED_COLUMNS)]` to enforce this in Pandas.

## 2025-05-31 - [PII Leakage in Logs via Missing Redaction Keys]
**Vulnerability:** The logging redaction utility `redact_text` did not include `user` or `user_id` in its sensitive key list. While `sanitize_pii` handled structured data, unstructured logs (like error messages or raw input dumps) leaked user identifiers.
**Learning:** Redaction utilities must align with PII definitions across the entire application. If a field is redacted in the database/structured view, it must also be redacted in unstructured logs.
**Prevention:** Maintain a centralized definition of "Sensitive Keys" that is shared between structured (PII sanitization) and unstructured (log redaction) utilities to ensure consistency.
