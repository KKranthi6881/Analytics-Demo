{{ simple_cte([
    ('prep_iterable_list','prep_iterable_list')
]) }}

SELECT
-- Id
  dim_iterable_list_sk,

  -- List Info
  iterable_list_description,
  iterable_list_type,
  iterable_list_name
FROM prep_iterable_list
