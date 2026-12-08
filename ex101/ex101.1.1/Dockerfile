ARG VERSION_TAG
FROM tier/gte:base-$VERSION_TAG

LABEL ImageName="Grouper Training 101.1.1"

ENV USERTOKEN=gte-101.1.1

COPY container_files/ /tmp/ex101/

# won't work if no files in here, since the folder won't be in git. Uncomment only if there are any property files to override
#COPY container_files/conf/ /opt/grouper/grouperWebapp/WEB-INF/classes/

# && setupFiles; \

RUN su -l postgres -c "pg_ctl -D /var/lib/pgsql/data -l /tmp/pg_logfile start" \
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

# runuser, not sudo: the build already runs as root, and sudo fails its PAM account check under the
# GitHub Actions buildx builder ("PAM account management error").  runuser keeps PATH like
# sudo --preserve-env=PATH did.
RUN . /usr/local/bin/library.sh \
    && . /usr/local/bin/librarySetupPipe.sh \
    && setupPipe_logging \
    && setupPipe_supervisordLog \
    && prep_conf && prep_finish \
    && (/usr/sbin/slapd -h "ldap:/// ldaps:/// ldapi:///" -u ldap &) \
    && while ! nc -z localhost 389 > /dev/null; do echo waiting for ldap to start; sleep 1; done \
    && su -l postgres -c "pg_ctl -D /var/lib/pgsql/data -l /tmp/pg_logfile start" \
    && while ! nc -z localhost 5432 > /dev/null; do echo waiting for postgres to start; sleep 3; done \
    && runuser -u tomcat -- ./bin/gsh.sh /tmp/ex101/grouper/bootstrap.gsh \
    && pkill -HUP slapd \
    && while nc -z localhost 389 > /dev/null; do echo waiting for ldap to stop; sleep 1; done \
    && su -l postgres -c "pg_ctl -D /var/lib/pgsql/data stop" \
    && while nc -z localhost 5432 > /dev/null; do echo waiting for postgres to stop; sleep 1; done
