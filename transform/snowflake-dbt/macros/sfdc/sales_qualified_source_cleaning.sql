{%- macro sales_qualified_source_cleaning(generated_source_column, opportunity_category_column) -%}

  CASE
    WHEN {{generated_source_column}} IN ('BDR Generated', 'SDR Generated')  
      AND {{opportunity_category_column}} IN ('Credit', 'Contract Reset')
        THEN 'AE Generated'
    WHEN {{generated_source_column}} = 'BDR Generated'
        THEN 'SDR Generated'
    WHEN {{generated_source_column}} = 'Channel Generated'
        THEN 'Partner Generated'
    ELSE {{generated_source_column}}
  END

{%- endmacro -%}
