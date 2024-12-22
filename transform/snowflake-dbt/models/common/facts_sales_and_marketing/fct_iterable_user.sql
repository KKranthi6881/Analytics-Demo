{{ simple_cte([
    ('prep_iterable_user','prep_iterable_user')
]) }}

SELECT
-- Ids
    dim_iterable_user_history_sk,
    iterable_user_fivetran_id,
    iterable_user_id,
    iterable_user_unsubscribed_channel_id,
    iterable_user_updated_date_id,
    iterable_user_signup_date_id,

-- Dates
    iterable_user_updated_at,
    iterable_user_updated_date,
    iterable_user_signup_date,
    iterable_user_signup_at,
    iterable_user_phone_number_updated_at
FROM prep_iterable_user