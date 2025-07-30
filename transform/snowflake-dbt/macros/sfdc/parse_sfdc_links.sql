{% macro parse_sfdc_links(text_field) %}

  "{{this.database}}".{{target.schema}}.regexp_to_array(
    {{ text_field }}, 
    '(?<=(gitlab.my.|na34.)salesforce.com\/)[0-9a-zA-Z]{15,18}|(?<=gitlab\.lightning\.force\.com\/lightning\/r\/(?:Account|Contact|Lead|Opportunity)\/)[0-9a-zA-Z]{15,18}(?=\/view)'
  )

{% endmacro %}

