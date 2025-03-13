{%- macro workday_current_hierarchy_loop(level) -%}

{% for level in range(10) %}
{% set level_num = level + 1 %}
        -- Level {{ level_num }}
        team_names[level]::VARCHAR AS level_{{ level_num }}_team_name,
        team_manager_names[level]::VARCHAR AS level_{{ level_num }}_team_manager_name,
        team_manager_employee_ids[level]::INT AS level_{{ level_num }}_team_manager_employee_id,
        team_codes[level]::VARCHAR AS level_{{ level_num }}_team_code,
        team_ids[level]::VARCHAR AS level_{{ level_num }}_team_id,

{% endfor %}
{%- endmacro -%}