# Company dbt: Global Employee & Leave Analytics

A dbt + Snowflake project that turns raw HR data from three countries (US, Germany, India) into clean, tested dimension and fact tables. Each country uses its own department names and leave codes, so the main job is to standardize them into one model that analysts can query.

Built while learning dbt and Snowflake, using a tutorial dataset.

## What this project shows

- **Layered modeling:** raw → staging → intermediate → marts
- **Seeds as mapping tables** to standardize country names, department names and leave types (for example `KRANK` in Germany and `SICK` in the US both become *Sick Leave*)
- **An incremental model** (`fct_leave`) that processes only new or changed rows, using `unique_key` and `is_incremental()`
- **Custom macros:** `days_to_hours`, `generate_schema_name`, and `incremental_data_load`, which loads new rows so the incremental run can be demonstrated
- **Data tests:** `unique`, `not_null` and `relationships` tests on the marts, plus a singular test with `warn` severity
- **Documentation:** source and model descriptions that feed `dbt docs`

## Lineage

```
raw.employees ───► stg_employees ───┐
raw.departments ─► stg_departments ─┼─► int_employees_standardized ─► dim_employee
                                    │                                  
                                    └─► dim_department
raw.leave_events ► stg_leave_events ──► int_leave_standardized ───────► fct_leave

seeds: country_mapping, department_mapping, leave_type_mapping
```

<!-- Add a screenshot of the DAG from `dbt docs serve`: ![DAG](docs/dag.png) -->

| Layer | Models | What it does |
|---|---|---|
| Staging | `stg_employees`, `stg_departments`, `stg_leave_events` | One model per raw table, with minimal changes |
| Intermediate | `int_employees_standardized`, `int_leave_standardized` | Joins the seeds to standardize country, department and leave type |
| Marts | `dim_employee`, `dim_department`, `fct_leave` | Final tables for analytics. `fct_leave` is incremental and also computes `hours_taken` |

Each layer builds in its own Snowflake schema (`STAGING`, `INTERMEDIATE`, `MARTS`, `SEEDS`). The `generate_schema_name` macro uses the schema name as written, instead of prefixing it with the target schema.

## Tech stack

Snowflake · dbt Core 1.12 · dbt-snowflake · Python managed with [uv](https://docs.astral.sh/uv/)

## Project structure

```
.
├── pyproject.toml            # Python dependencies (dbt-core, dbt-snowflake)
└── company_dbt/
    ├── dbt_project.yml
    ├── DDL_from_snowflake.sql   # Snowflake setup: database, schemas, stage, raw tables
    ├── models/
    │   ├── staging/             # sources.yml + stg_* models
    │   ├── intermediate/        # int_* models
    │   └── marts/               # dim_* and fct_* models + tests
    ├── seeds/                   # country, department and leave-type mappings
    ├── macros/                  # days_to_hours, generate_schema_name, incremental_data_load
    └── tests/                   # singular tests
```

## Setup

**1. Install dependencies**

```bash
git clone https://github.com/gawon1234/companydbt.git
cd companydbt
uv sync
```

**2. Create the Snowflake objects**

Run `company_dbt/DDL_from_snowflake.sql` in Snowflake. It creates the `COMPANY` database, the schemas, a file format, an internal stage and the raw tables. Then load your raw CSV files into `COMPANY.RAW` with `PUT` and `COPY INTO`. The raw CSV files are not included in this repo.

**3. Add a dbt profile**

Create `~/.dbt/profiles.yml`. Keep credentials out of the repo by reading the password from an environment variable:

```yaml
company_dbt:
  target: dev
  outputs:
    dev:
      type: snowflake
      account: <your_account>
      user: <your_user>
      password: "{{ env_var('SNOWFLAKE_PASSWORD') }}"
      role: <your_role>
      warehouse: <your_warehouse>
      database: COMPANY
      schema: dbt_schema
      threads: 1
```

**4. Check the connection**

```bash
cd company_dbt
uv run dbt debug
```

## Run it

```bash
uv run dbt seed      # load the mapping tables
uv run dbt build     # run all models and tests, in dependency order
```

**Incremental demo:** `fct_leave` starts with 90 rows. Load 12 new leave events, then run only that model.

```bash
uv run dbt run-operation incremental_data_load
uv run dbt run --select fct_leave     # fct_leave grows to 102 rows
```

**View the docs:**

```bash
uv run dbt docs generate
uv run dbt docs serve
```

## Tests

| Model | Test |
|---|---|
| `dim_employee` | `employee_id` is unique and not null; `department_id` exists in `dim_department` |
| `dim_department` | `department_id` is unique and not null |
| `fct_leave` | `leave_id` is unique and not null; `employee_id` is not null and exists in `dim_employee` |
| `fct_leave` (singular) | `assert_days_taken_positive` warns if any leave has `days_taken < 1` |
