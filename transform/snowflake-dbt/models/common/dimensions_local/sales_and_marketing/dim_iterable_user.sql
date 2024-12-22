{{ simple_cte([
    ('prep_iterable_user','prep_iterable_user')
]) }}


SELECT

-- Ids
  dim_iterable_user_history_sk,

  -- Hashes
  iterable_user_email_hash,
  iterable_user_first_name_hash,
  iterable_user_last_name_hash,
  iterable_user_phone_number_hash,

  -- User Info
  iterable_user_signup_source,
  iterable_user_email_list_id_array,
  iterable_user_phone_number_carrier,
  iterable_user_phone_number_country_code_iso,
  iterable_user_phone_number_line_type,
  iterable_user_additional_properties,
  iterable_user_unsubscribed_channel_type,
  iterable_user_unsubscribed_channel_name,
  iterable_user_unsubscribed_channel_message_medium
FROM prep_iterable_user
