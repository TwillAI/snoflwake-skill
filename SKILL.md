---
name: snowflake-platform
description: Build and deploy applications on Snowflake's AI Data Cloud using the snow CLI, Cortex AI functions, Native Apps, and Snowpark. Use when working with Snowflake, writing Cortex AI queries, deploying Native Apps, or connecting to Snowflake from code.
---

# Snowflake Platform Skill

Build and deploy applications on Snowflake's AI Data Cloud using the snow CLI, Cortex AI functions, Native Apps, and Snowpark.

## Setup — Create Config from Environment Variables

Before any Snowflake work, run the setup script to write `~/.snowflake/rsa_key.p8` and `~/.snowflake/config.toml` from env vars.

The user is expected to have already generated an RSA key pair and registered the public key in Snowflake (`ALTER USER ... SET RSA_PUBLIC_KEY=...`).

### Required Environment Variables

| Variable                | Example                            | Purpose                         |
| ----------------------- | ---------------------------------- | ------------------------------- |
| `SNOWFLAKE_ACCOUNT`     | `orgname-accountname`              | Organization-account identifier |
| `SNOWFLAKE_USER`        | `USERNAME`                         | Snowflake username              |
| `SNOWFLAKE_PRIVATE_KEY` | `-----BEGIN PRIVATE KEY-----\n...` | PKCS#8 private key content      |

### Optional Environment Variables

| Variable              | Example      |
| --------------------- | ------------ |
| `SNOWFLAKE_WAREHOUSE` | `COMPUTE_WH` |
| `SNOWFLAKE_DATABASE`  | `MY_DB`      |
| `SNOWFLAKE_SCHEMA`    | `PUBLIC`     |
| `SNOWFLAKE_ROLE`      | `SYSADMIN`   |

### Run Setup

```bash
bash ~/.cursor/skills/snowflake-platform/scripts/setup-config.sh
snow connection test -c default
```

## Quick Start

```bash
pip install snowflake-cli
snow --version  # Should show 3.14.0+
```

## When to Use This Skill

**Use when:**

- Building applications on Snowflake platform
- Using Cortex AI functions in SQL queries
- Developing Native Apps for Marketplace
- Working with Snowpark Python

**Don't use when:**

- Building Streamlit apps (use `streamlit-snowflake` skill)
- Need data engineering/ETL patterns
- Working with BI tools (Tableau, Looker)

## Cortex AI Functions

Snowflake Cortex provides LLM capabilities directly in SQL. Functions are in the `SNOWFLAKE.CORTEX` schema.

### Core Functions

| Function    | Purpose                        | GA Status   |
| ----------- | ------------------------------ | ----------- |
| COMPLETE    | Text generation from prompt    | GA Nov 2025 |
| SUMMARIZE   | Summarize text                 | GA          |
| TRANSLATE   | Translate between languages    | GA Sep 2025 |
| SENTIMENT   | Sentiment analysis             | GA Jul 2025 |
| AI_FILTER   | Natural language filtering     | GA Nov 2025 |
| AI_CLASSIFY | Categorize text/images         | GA Nov 2025 |
| AI_AGG      | Aggregate insights across rows | GA Nov 2025 |

### COMPLETE Function

```sql
SELECT SNOWFLAKE.CORTEX.COMPLETE(
    'llama3.1-70b',
    'Explain quantum computing in one sentence'
) AS response;

-- With conversation history
SELECT SNOWFLAKE.CORTEX.COMPLETE(
    'llama3.1-70b',
    [
        {'role': 'system', 'content': 'You are a helpful assistant'},
        {'role': 'user', 'content': 'What is Snowflake?'}
    ]
) AS response;

-- With options
SELECT SNOWFLAKE.CORTEX.COMPLETE(
    'mistral-large2',
    'Summarize this document',
    {'temperature': 0.3, 'max_tokens': 500}
) AS response;
```

**Available Models:** `llama3.1-70b`, `llama3.1-8b`, `llama3.2-3b`, `mistral-large2`, `mistral-7b`, `snowflake-arctic`, `gemma-7b`, `claude-3-5-sonnet` (200K context)

### SUMMARIZE Function

```sql
SELECT SNOWFLAKE.CORTEX.SUMMARIZE(article_text) AS summary
FROM articles LIMIT 10;
```

### TRANSLATE Function

```sql
SELECT SNOWFLAKE.CORTEX.TRANSLATE(review_text, '', 'en') AS translated
FROM international_reviews;
```

### AI_FILTER

```sql
SELECT * FROM customer_feedback
WHERE AI_FILTER(feedback_text, 'mentions shipping problems or delivery delays');
```

Best practice: always combine AI_FILTER with traditional SQL predicates to reduce dataset before AI processing.

### AI_CLASSIFY

```sql
SELECT ticket_id,
    AI_CLASSIFY(description, ['billing', 'technical', 'shipping', 'other']) AS category
FROM support_tickets;
```

## Authentication

### Account Identifier Formats

| Format               | Example         | Used For                         |
| -------------------- | --------------- | -------------------------------- |
| Organization-Account | irjoewf-wq46213 | REST API URLs, connection config |
| Account Locator      | NZ90655         | JWT claims (iss, sub)            |

**These are NOT interchangeable!** Discover your account locator: `SELECT CURRENT_ACCOUNT();`

### JWT Claim Format

```
iss: ACCOUNT_LOCATOR.USERNAME.SHA256:fingerprint
sub: ACCOUNT_LOCATOR.USERNAME
```

## Snow CLI Commands

```bash
snow init                             # Initialize project
snow sql -q "SELECT 1"               # Execute SQL
snow sql -f query.sql                 # Execute from file
snow app run                          # Deploy and run locally
snow app deploy                       # Upload to stage only
snow app teardown                     # Remove app
snow app version create V1_0          # Create version
snow streamlit deploy --replace       # Deploy Streamlit
snow stage list                       # List stages
```

## Native App Development

### Project Structure

```
my_native_app/
├── snowflake.yml
├── manifest.yml
├── setup_script.sql
├── app/
│   └── streamlit/
│       ├── environment.yml
│       └── streamlit_app.py
└── scripts/
    └── setup.sql
```

### snowflake.yml

```yaml
definition_version: 2

native_app:
  name: my_app
  package:
    name: my_app_pkg
    distribution: external
  application:
    name: my_app
  source_stage: stage/dev
  artifacts:
    - src: manifest.yml
      dest: manifest.yml
    - src: setup_script.sql
      dest: setup_script.sql
    - src: app/streamlit/environment.yml
      dest: streamlit/environment.yml
    - src: app/streamlit/streamlit_app.py
      dest: streamlit/streamlit_app.py
  enable_release_channels: true
```

### External Access Integration

Native Apps calling external APIs need this setup:

```sql
CREATE OR REPLACE NETWORK RULE MY_APP_UTILS.PUBLIC.api_rule
  MODE = EGRESS TYPE = HOST_PORT VALUE_LIST = ('api.example.com:443');

CREATE OR REPLACE EXTERNAL ACCESS INTEGRATION my_app_integration
  ALLOWED_NETWORK_RULES = (MY_APP_UTILS.PUBLIC.api_rule) ENABLED = TRUE;

GRANT USAGE ON INTEGRATION my_app_integration TO APPLICATION MY_APP;

-- CRITICAL: must repeat after EVERY snow app run
ALTER STREAMLIT MY_APP.config_schema.my_streamlit
  SET EXTERNAL_ACCESS_INTEGRATIONS = (my_app_integration);
```

## REST API (SQL API v2)

Endpoint: `https://{org-account}.snowflakecomputing.com/api/v2/statements`

### Required Headers

```typescript
const headers = {
  Authorization: `Bearer ${jwt}`,
  "Content-Type": "application/json",
  Accept: "application/json", // REQUIRED — "null" error if missing
  "User-Agent": "MyApp/1.0",
};
```

### Async Query Handling

Even simple queries return async (HTTP 202). Always implement polling:

```typescript
const submit = await fetch(url, { method: "POST", headers, body });
const { statementHandle } = await submit.json();

while (true) {
  const status = await fetch(`${url}/${statementHandle}`, { headers });
  if (status.status === 200) break;
  if (status.status === 202) {
    await sleep(2000);
    continue;
  }
}
```

## Snowpark Python

### Session Setup

```python
from snowflake.snowpark import Session

session = Session.builder.configs({
    "account": "orgname-accountname",
    "user": "USERNAME",
    "private_key_path": "~/.snowflake/rsa_key.p8",
    "authenticator": "SNOWFLAKE_JWT",
    "warehouse": "COMPUTE_WH",
    "database": "MY_DB",
    "schema": "PUBLIC"
}).create()
```

### DataFrame Operations

```python
df = session.table("MY_TABLE")
result = df.filter(df["STATUS"] == "ACTIVE") \
           .select("ID", "NAME", "CREATED_AT") \
           .sort("CREATED_AT", ascending=False)
result.show()
rows = result.collect()
```

### Row Access (Common Gotcha)

```python
# WRONG — dict() doesn't work on Snowpark Row
config = dict(result[0])

# CORRECT — access columns explicitly
row = result[0]
value = row['COLUMN_A']
```

### UDFs and Stored Procedures

```python
from snowflake.snowpark.functions import udf, sproc

@udf(name="my_udf", replace=True)
def my_udf(x: int) -> int:
    return x * 2

@sproc(name="my_sproc", replace=True)
def my_sproc(session: Session, table_name: str) -> str:
    return f"Row count: {session.table(table_name).count()}"
```

## Known Issues

1. **Account ID confusion** — Use org-account for URLs/config, account locator for JWT claims
2. **External access reset** — `snow app run` clears integration attachments; re-run ALTER STREAMLIT after each deploy
3. **Release channel syntax** — Legacy SQL doesn't work with release channels; use snow CLI instead
4. **Artifact nesting** — List individual files in snowflake.yml artifacts, not directories
5. **REFERENCE_USAGE missing** — Always grant REFERENCE_USAGE before `snow app run` when using external databases
6. **REST API missing Accept header** — Use consistent headers for all requests (submit, poll, cancel)
7. **Memory leaks in connector 4.x** — Reuse connections; don't create per-iteration (fix expected in v4.3.0)
8. **AI throttling** — Implement exponential backoff for Cortex AI functions during peak usage
