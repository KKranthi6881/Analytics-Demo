SELECT

-- Ids
    iterable_user_unique_id,
    iterable_user_fivetran_id,
    iterable_user_id,
    iterable_user_unsubscribed_channel_id,

-- Hashes
    iterable_user_email_hash,
    iterable_user_first_name_hash,
    iterable_user_last_name_hash,
    iterable_user_phone_number_hash,

-- Dates
    iterable_user_updated_at,
    iterable_user_updated_date,
    iterable_user_signup_at,
    iterable_user_signup_date,

-- Dimensions
    iterable_user_signup_source,
    iterable_user_email_list_id_array,
    iterable_user_phone_number_carrier,
    iterable_user_phone_number_country_code_iso,
    iterable_user_phone_number_line_type,
    iterable_user_additional_properties,
    iterable_user_unsubscribed_channel_type,
    iterable_user_unsubscribed_channel_name,
    iterable_user_unsubscribed_channel_message_medium
FROM {{ ref('prep_iterable_user')}}