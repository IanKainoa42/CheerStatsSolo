## 2024-05-22 - [Data Ingestion Input Length Validation]
**Vulnerability:** The Python data pipeline accepted unlimited string lengths for `name`, `user_id`, `category`, and `outcome`, potentially leading to Denial of Service (DoS) via database bloat or memory exhaustion.
**Learning:** Normalization logic (e.g., mapping categories to a whitelist) can serve as an implicit security layer. In this case, `Transformer.normalize` mapped unknown categories to "Other", inadvertently protecting the `category` field from length attacks before explicit validation was even reached.
**Prevention:** Explicitly validate input lengths for all string fields at the earliest entry point (validation layer), even if downstream steps seem to handle them. Trust but verify.
