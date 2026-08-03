CREATE DATABASE grouper;
CREATE USER grouper WITH ENCRYPTED PASSWORD 'pass';
GRANT ALL PRIVILEGES ON DATABASE grouper TO grouper;

CREATE DATABASE hr;
CREATE USER hr_owner WITH ENCRYPTED PASSWORD 'pass';
GRANT ALL PRIVILEGES ON DATABASE hr TO hr_owner;

CREATE DATABASE sis;
CREATE USER sis_owner WITH ENCRYPTED PASSWORD 'pass';
GRANT ALL PRIVILEGES ON DATABASE sis TO sis_owner;

CREATE USER hr_grouper_svc PASSWORD 'pass';
CREATE USER sis_grouper_svc PASSWORD 'pass';

\c grouper postgres
GRANT ALL ON SCHEMA public TO grouper;

\c hr postgres
GRANT ALL ON SCHEMA public TO hr_owner;
/*GRANT SELECT ON ALL TABLES IN SCHEMA public TO hr_grouper_svc;*/

\c hr hr_owner
/* not working with v15 ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT ON TABLES TO hr_grouper_svc; */ 
ALTER DEFAULT PRIVILEGES FOR ROLE hr_owner IN SCHEMA public GRANT SELECT ON TABLES TO hr_grouper_svc;

\c sis postgres
GRANT ALL ON SCHEMA public TO sis_owner;
/*GRANT SELECT ON ALL TABLES IN SCHEMA public TO sis_grouper_svc;*/

\c sis sis_owner
/* not working with v15 ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT ON TABLES TO sis_grouper_svc; */
ALTER DEFAULT PRIVILEGES FOR ROLE sis_owner IN SCHEMA public GRANT SELECT ON TABLES TO sis_grouper_svc;


/* note - default privileges only apply for the user running the command; need to create future objects as the schema owner */
