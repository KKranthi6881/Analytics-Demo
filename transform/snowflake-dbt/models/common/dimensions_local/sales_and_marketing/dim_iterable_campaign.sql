{{ simple_cte([
    ('prep_iterable_campaign','prep_iterable_campaign')
]) }}

SELECT
-- IDs
  iterable_campaign_sk,

  -- Campaign Info
  iterable_campaign_state,
  iterable_campaign_name,
  iterable_campaign_type,
  iterable_campaign_message_medium,
  iterable_campaign_list_id_array,
  iterable_campaign_suppression_list_id_array
FROM prep_iterable_campaign
