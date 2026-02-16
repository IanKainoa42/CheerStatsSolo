import re

def sanitize_pii(row_data):
    """
    Redacts sensitive PII fields from a row dictionary.
    Returns a new dictionary with redacted values.
    """
    if not isinstance(row_data, dict):
        return row_data

    safe_row = row_data.copy()
    # Redact sensitive fields
    if 'user_id' in safe_row:
        safe_row['user_id'] = "***REDACTED***"
    if 'notes' in safe_row:
        safe_row['notes'] = "***REDACTED***"
    if 'user' in safe_row:
        safe_row['user'] = "***REDACTED***"
    return safe_row

def sanitize_for_logging(anomalies):
    """
    Sanitize anomaly data for logging to prevent PII leakage.
    Returns a list of sanitized anomaly dictionaries.
    """
    if not isinstance(anomalies, list):
        return anomalies

    sanitized = []
    # Only process the first few for examples
    for anomaly in anomalies[:3]:
        safe_anomaly = anomaly.copy()
        if 'row' in safe_anomaly:
            safe_anomaly['row'] = sanitize_pii(safe_anomaly['row'])
        sanitized.append(safe_anomaly)
    return sanitized

def redact_text(text):
    """
    Redacts sensitive information from a string, such as API keys in URLs.
    Also serves as a general sanitizer for text fields that might inadvertently contain secrets.
    """
    if not isinstance(text, str):
        return text

    # Redact common secret patterns in URL parameters or key-value pairs
    # Matches ?key=value, &key=value, or whitespace/start key=value
    # keys: api_key, token, secret, password, key, access_token

    # We want to match the key name and the equals sign, preceded by a delimiter or boundary
    # Delimiters: ?, &, space, or start of string

    # Pattern explanation:
    # ( ... ) capture group 1: The prefix + key + =
    #   (?:[?&\s]|^) : Non-capturing group for delimiter: ?, &, whitespace, or start of string
    #   (?:api_key|token|secret|password|access_token) : The sensitive key names (removed 'key' to be safer/less aggressive on generic words)
    #   = : The equals sign
    # [^&\s]+ : The value (anything not & or whitespace)

    # Note: 'key' is common so I removed it from the loose match.
    # But I will add a specific one for URL params ?key= or &key=

    # 1. URI / Connection Strings (scheme://user:password@host)
    # Matches: postgres://user:pass@host, redis://:pass@host
    # Group 1: scheme:// + user + :
    # Group 2: password (anything until @ or whitespace)
    # Group 3: @
    # Security Enhancement: Use non-greedy match that respects URI boundaries (://) to avoid
    # swallowing multiple URIs or leaking passwords containing raw '@' characters.
    uri_pattern = r'([a-zA-Z][a-zA-Z0-9+\-.]*://[^:@\s]*:)((?:(?!://)[^\s])*)(@)'
    text = re.sub(uri_pattern, r'\1***REDACTED***\3', text)

    # Expanded pattern to match:
    # 1. Any key containing password, secret, token (e.g. user_password, api_secret, auth_token)
    #    Allows prefix and suffix with alphanumeric, underscore, hyphen.
    #    (Note: might redact words like 'secretary' or 'tokenism', considered acceptable collateral)
    # 2. Specific keys: api_key, private_key, access_key, auth_key (with optional separator), and prefixes
    # 3. session_id, sid (strict or suffix match)

    p_broad = r'[a-zA-Z0-9_-]*(?:password|secret|token)[a-zA-Z0-9_-]*'
    p_key = r'[a-zA-Z0-9_-]*(?:api|private|access|auth)[_-]key'
    p_sid = r'[a-zA-Z0-9_-]*_sid|sid|session[_-]?id'
    p_pii = r'user(?:_id)?'

    sensitive_keys_pattern = f'(?:{p_broad}|{p_key}|{p_sid}|{p_pii})'

    # 1.5 Broad URL/KV matching (covers things like user_password=...)
    # Matches ?key=value, &key=value, or whitespace/start key=value
    pattern_broad_url = r'((?:[?&;\s]|^)' + sensitive_keys_pattern + r'\s*=\s*)([^&;\s]+)'
    text = re.sub(pattern_broad_url, r'\1***REDACTED***', text, flags=re.IGNORECASE)

    # 2. High confidence keys (token, secret, password) - loose matching
    # Updated to handle optional whitespace around equals sign: key = value
    # Added client_secret, auth_token, api_secret, private_key, session_id, sid
    # Added ';' as delimiter for cookie support
    # Added user_id, user to prevent PII leaks
    pattern_high = r'((?:[?&;\s]|^)(?:api_key|token|secret|password|access_token|client_secret|auth_token|api_secret|private_key|session_id|sid|user_id|user)\s*=\s*)([^&;\s]+)'
    text = re.sub(pattern_high, r'\1***REDACTED***', text, flags=re.IGNORECASE)

    # 3. Generic 'key' - strict URL param matching (?key= or &key= or start of string)
    # Also handles whitespace: ?key = value
    pattern_key = r'((?:[?&]|^)key\s*=\s*)([^&\s]+)'
    text = re.sub(pattern_key, r'\1***REDACTED***', text, flags=re.IGNORECASE)

    # 4. JSON/Dict style matching ("key": "value" or 'key': 'value')
    # Updated to handle escaped quotes correctly to prevent redaction bypass and log corruption.
    # Matches: "password": "...", 'token': '...'

    # List of sensitive keys
    # Added user_id, user to prevent PII leaks
    keys_pattern = r'(?:api_key|token|secret|password|access_token|client_secret|auth_token|api_secret|private_key|session_id|sid|user_id|user)'

    # Regex Explanation:
    # Group 1: Key part including quotes and colon (e.g., "password": )
    # Alternation for Value:
    #   Option A (Double Quotes):
    #     Group 2: Opening "
    #     Group 3: Content (non-greedy, matches any char that is NOT " or is an escaped char)
    #   Option B (Single Quotes):
    #     Group 4: Opening '
    #     Group 5: Content (non-greedy, matches any char that is NOT ' or is an escaped char)

    # Extended to match unquoted numeric/boolean/null values
    pattern_json = r'((?:["\'])' + sensitive_keys_pattern + r'(?:["\'])\s*:\s*)(?:(")((?:[^"\\]|\\.)*?)"|(\')((?:[^\'\\]|\\.)*?)\'|((?:true|false|null|[0-9.eE+-]+)))'

    def redact_json_callback(match):
        prefix = match.group(1)
        if match.group(2): # Double quote matched
            quote = '"'
            return f"{prefix}{quote}***REDACTED***{quote}"
        elif match.group(4): # Single quote matched
            quote = "'"
            return f"{prefix}{quote}***REDACTED***{quote}"
        else: # Unquoted value matched (Group 6)
            return f"{prefix}***REDACTED***"

    text = re.sub(pattern_json, redact_json_callback, text, flags=re.IGNORECASE)

    # 5. Security Headers (X-Api-Key, etc.)
    # Matches X-Api-Key: value
    # Added [\t ]* to allow indentation in logs
    header_pattern = r'((?:^|[\r\n])[\t ]*(?:X-Api-Key|X-Auth-Token|X-Secret-Key|X-Access-Token)\s*:\s*)([^\r\n]+)'
    text = re.sub(header_pattern, r'\1***REDACTED***', text, flags=re.IGNORECASE)

    # 6. Authorization Headers
    # Handles:
    # Authorization: Bearer <token> -> Authorization: Bearer ***REDACTED***
    # Authorization: <token>        -> Authorization: ***REDACTED***
    def redact_auth_callback(match):
        prefix = match.group(1) # "Authorization: " (captured space)
        value = match.group(2)
        # Check if value has scheme (Two parts: Scheme Token)
        # We assume scheme is a single word without spaces.
        parts = value.strip().split()
        if len(parts) >= 2:
            # Keep scheme (parts[0]), redact rest
            return f"{prefix}{parts[0]} ***REDACTED***"
        else:
            # No scheme, redact everything
            return f"{prefix}***REDACTED***"

    auth_pattern = r'(Authorization:\s*)([^\r\n]*)'
    text = re.sub(auth_pattern, redact_auth_callback, text, flags=re.IGNORECASE)

    return text

def sanitize_csv_injection(text):
    """
    Neutralizes potential CSV/Formula Injection attacks by prefixing
    strings starting with dangerous characters (=, +, -, @) with a single quote.

    This prevents spreadsheet software (Excel, Google Sheets) from executing
    the cell content as a formula.
    """
    if not isinstance(text, str):
        return text

    # Dangerous start characters for CSV injection
    dangerous_starts = ('=', '+', '-', '@')

    # Check if text starts with dangerous char, ignoring leading whitespace/control chars
    if text.strip().startswith(dangerous_starts):
        return f"'{text}"

    return text
