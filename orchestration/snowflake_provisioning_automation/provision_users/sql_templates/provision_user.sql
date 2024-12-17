-- assumes securityadmin role and admin warehouse are being used
SET username = (select upper(:username));
SET email = (select lower(:email));

CREATE USER identifier($username)
  LOGIN_NAME = $email
  DISPLAY_NAME = $username
  EMAIL = $email
  DEFAULT_WAREHOUSE = 'DEV_XS'
  TYPE = 'PERSON';

CREATE ROLE identifier($username);

GRANT ROLE identifier($username) TO ROLE "SYSADMIN";
GRANT ROLE identifier($username) TO USER identifier($username);

ALTER USER identifier($username) SET DEFAULT_ROLE = identifier($username);
