{# Use a model's custom schema exactly as given, without prefixing the target schema. #}
{% macro generate_schema_name(custom_schema_name, node) %}
    {{ custom_schema_name if custom_schema_name else target.schema }}
{% endmacro %}