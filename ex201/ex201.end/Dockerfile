ARG VERSION_TAG
FROM tier/gte:101.1.1-$VERSION_TAG

LABEL author="tier-packaging@internet2.edu <tier-packaging@internet2.edu>" \
      Vendor="TIER" \
      ImageType="Grouper Training" \
      ImageName=$imagename \
      ImageOS=centos7

ENV USERTOKEN=gte-201.end

COPY container_files/ /tmp/ex201.end/

# won't work if no files in here, since the folder won't be in git. Uncomment only if there are any property files to override
#COPY container_files/conf/ /opt/grouper/grouperWebapp/WEB-INF/classes/

#  && setupFiles
RUN . /usr/local/bin/library.sh \
    && . /usr/local/bin/librarySetupPipe.sh \
    && setupPipe_logging \
    && setupPipe_supervisordLog \
    && prep_conf && prep_finish \
    && (/usr/sbin/slapd -h "ldap:/// ldaps:/// ldapi:///" -u ldap &) \
    && while ! nc -z localhost 389 > /dev/null; do echo waiting for ldap to start; sleep 1; done \
    && su -l postgres -c "pg_ctl -D /var/lib/pgsql/data -l /tmp/pg_logfile start" \
    && while ! nc -z localhost 5432 > /dev/null; do echo waiting for postgres to start; sleep 3; done \
    && cd /opt/grouper/grouperWebapp/WEB-INF \
    && sudo --preserve-env=PATH -u tomcat bin/gsh.sh /tmp/ex201.end/grouper/bootstrap.gsh \
    && pkill -HUP slapd \
    && while nc -z localhost 389 > /dev/null; do echo waiting for ldap to stop; sleep 1; done \
    && su -l postgres -c "pg_ctl -D /var/lib/pgsql/data stop" \
    && while nc -z localhost 5432 > /dev/null; do echo waiting for postgres to stop; sleep 1; done
