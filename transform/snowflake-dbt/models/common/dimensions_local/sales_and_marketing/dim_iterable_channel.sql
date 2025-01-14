
{{ simple_cte([
    ('iterable_channel_source', 'iterable_channel_source')
]) }},

final AS (

  SELECT DISTINCT
    iterable_channel_id,
    iterable_channel_type,
    iterable_channel_message_medium,
    iterable_channel_name
  FROM iterable_channel_source

)

SELECT *
FROM final
