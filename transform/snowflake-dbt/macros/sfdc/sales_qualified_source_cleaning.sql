{%- macro sales_qualified_source_cleaning(generated_source_column, opportunity_category_column) -%}

  CASE
    WHEN {{opportunity_category_column}} = 'Credit'
      THEN 'AE Generated'
    WHEN {{generated_source_column}} = 'BDR Generated'
      THEN 'SDR Generated'
    WHEN {{generated_source_column}} = 'Channel Generated'
      THEN 'Partner Generated'
    ELSE {{generated_source_column}}
  END

{%- endmacro -%}
