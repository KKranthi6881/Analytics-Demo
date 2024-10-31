{% macro set_model_warehouse() -%}

    {%- if execute -%}

      {%- set production_targets = production_targets() -%}

      {%- set full_refresh_warehouse_size = kwargs.get('full_refresh_warehouse_size') or kwargs.get('f') -%}
      {%- if (varargs | length) == 0 -%}
          {% set incremental_warehouse_size =  target.warehouse.split('_')[1] %}
      {%- else -%}
          {% set incremental_warehouse_size = varargs[0] %}
      {% endif %}

      {%- if not is_incremental() and full_refresh_warehouse_size  -%}
        {%- set custom_warehouse_size = full_refresh_warehouse_size -%}
      {%- else -%}
        {%- set custom_warehouse_size = incremental_warehouse_size -%}
      {%- endif -%}

      {%- set warehouse_name -%}
        {%- if target.name in ('prod','docs') -%}   
          TRANSFORMING_{{ custom_warehouse_size | trim }}
        {%- else -%}       
          DEV_{{ custom_warehouse_size | trim }}
        {%- endif -%}
      {%- endset -%}

      {%- set warehouse_query -%}
        USE WAREHOUSE {{ warehouse_name }};
      {%- endset -%}

      {%- do run_query(warehouse_query) -%}

    {%- endif -%}

{%- endmacro %}
