{#
  Macro: create_post_dbt_indexes
  Purpose: Chama a função PostgreSQL `create_post_dbt_indexes()` para criar
           indexes de performance nas tabelas do Data Warehouse após cada execução DBT.
  Invocation: Chamada automaticamente via hook `on-run-end` no dbt_project.yml.
  Requires: A função `create_post_dbt_indexes()` deve existir no PostgreSQL
            (definida em postgres/init/).
  Guard: O bloco `{% if execute %}` garante que o macro só executa durante
         uma run real (não durante `dbt compile` ou `dbt parse`).
#}
{% macro create_post_dbt_indexes() %}
    {% if execute %}
        {% do run_query("SELECT create_post_dbt_indexes()") %}
        {{ log("Post-DBT indexes created", info=True) }}
    {% endif %}
{% endmacro %}
