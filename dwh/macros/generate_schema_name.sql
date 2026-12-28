{# В ClickHouse «схема» dbt — это база данных; используем имена слоёв как есть: stg, dwh, marts #}
{% macro generate_schema_name(custom_schema_name, node) -%}
    {{ custom_schema_name if custom_schema_name is not none else target.schema }}
{%- endmacro %}
