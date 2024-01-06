ARG VERSION_TAG
FROM tier/gte:base-$VERSION_TAG

LABEL author="tier-packaging@internet2.edu <tier-packaging@internet2.edu>" \
      Vendor="TIER" \
      ImageType="Grouper Training" \
      ImageName=$imagename \
      ImageOS=centos7

ENV USERTOKEN=gte-101.1.1

COPY container_files/ /tmp/ex101/

# won't work if no files in here, since the folder won't be in git. Uncomment only if there are any property files to override
#COPY container_files/conf/ /opt/grouper/grouperWebapp/WEB-INF/classes/

# && setupFiles; \

RUN (/usr/sbin/slapd -h "ldap:/// ldaps:/// ldapi:///" -u ldap &) \
    && while ! nc -z localhost 389 > /dev/null; do echo waiting for ldap to start; sleep 1; done \
    && ldapadd -x -D cn=root,dc=internet2,dc=edu -w password -f /tmp/ex101/ldap/users.ldif \
    && pkill -HUP slapd \
    && su -l postgres -c "pg_ctl -D /var/lib/pgsql/data -l /tmp/pg_logfile start" \
    && while ! nc -z localhost 5432 > /dev/null; do echo waiting for postgres to start; sleep 3; done \
    && psql -U hr_owner -d hr -f /tmp/ex101/postgres/hr_depts.sql \
    && psql -U hr_owner -d hr -f /tmp/ex101/postgres/hr_jobs.sql \
    && psql -U sis_owner -d sis -f /tmp/ex101/postgres/sis_programs.sql \
    && psql -U sis_owner -d sis -f /tmp/ex101/postgres/sis_courses.sql \
    && psql -U sis_owner -d sis -f /tmp/ex101/postgres/sis_enrollment.sql \
    && su -l postgres -c "pg_ctl -D /var/lib/pgsql/data stop" \
    && while nc -z localhost 5432 > /dev/null; do echo waiting for postgres to stop; sleep 1; done \
    && cd /opt/grouper/grouperWebapp/WEB-INF \
    && rsync -avzpl libUiAndDaemon/* lib/

RUN . /usr/local/bin/library.sh \
    && . /usr/local/bin/librarySetupPipe.sh \
    && setupPipe_logging \
    && setupPipe_supervisordLog \
    && prep_conf && prep_finish \
    && (/usr/sbin/slapd -h "ldap:/// ldaps:/// ldapi:///" -u ldap &) \
    && while ! nc -z localhost 389 > /dev/null; do echo waiting for ldap to start; sleep 1; done \
    && su -l postgres -c "pg_ctl -D /var/lib/pgsql/data -l /tmp/pg_logfile start" \
    && while ! nc -z localhost 5432 > /dev/null; do echo waiting for postgres to start; sleep 3; done \
    && sudo --preserve-env=PATH -u tomcat ./bin/gsh.sh /tmp/ex101/grouper/bootstrap.gsh \
    && pkill -HUP slapd \
    && while nc -z localhost 389 > /dev/null; do echo waiting for ldap to stop; sleep 1; done \
    && su -l postgres -c "pg_ctl -D /var/lib/pgsql/data stop" \
    && while nc -z localhost 5432 > /dev/null; do echo waiting for postgres to stop; sleep 1; done
