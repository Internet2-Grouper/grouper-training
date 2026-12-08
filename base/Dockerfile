# Can't use idp v5 yet; it requires Tomcat 10 which uses jakarta-servlet, while Grouper is Tomcat 9 and javax-servlet
FROM i2incommon/shib-idp:4.3.3_20240715_rocky8_multiarch AS idp
#FROM i2incommon/shib-idp:5.2.3_20260727_rocky10_multiarch AS idp

# Grouper version for the entire GTE
FROM i2incommon/grouper:7.10.0

# Disable docker HEALTHCHECK inherited from tier/shib-sp
HEALTHCHECK NONE

LABEL author="tier-packaging@internet2.edu <tier-packaging@internet2.edu>" \
      Vendor="Internet2" \
      ImageType="Grouper" \
      ImageName="Grouper Training" \
      Version="202611b" \
      ImageOS=rocky9

ENV ENV=training \
    USERTOKEN=gte-base


# Add shib-sp repo (similar to base shib-sp image build)
COPY container_files/repos/shibboleth.repo /etc/yum.repos.d/security:shibboleth.repo

# Basic packages, add postgres, plus add back apache, supervisord, and shibboleth
# Add postgres (list available versions with `dnf module list postgresql`)
#    Ref: https://www.baeldung.com/ops/postgresql-docker-setup
#    Ref: https://www.digitalocean.com/community/tutorials/how-to-install-and-use-postgresql-on-rocky-linux-8
#
# OpenLDAP server (slapd): RHEL 9 does not ship openldap-servers, and Rocky dropped it from the Plus
# repo after 9.6 (the 202611b build failed with "No match for argument: openldap-servers").  Install
# the last Rocky build from the 9.6 vault.  openldap-servers requires the exact same openldap version,
# so openldap is downgraded and openldap-clients and openldap-compat (needed by shibboleth for
# libldap_r-2.4) installed at that version too, then all four are versionlocked so a later dnf install
# does not pull openldap forward and break slapd.
# uname -m is x86_64 or aarch64, matching the vault directory names, so this works for both platforms.
RUN ARCH=$(uname -m) \
    && VAULT="https://dl.rockylinux.org/vault/rocky/9.6" \
    && LDAPVER="2.6.8-4.el9.0.1.$ARCH" \
    && dnf downgrade -y "$VAULT/BaseOS/$ARCH/os/Packages/o/openldap-$LDAPVER.rpm" \
    && dnf install -y "$VAULT/BaseOS/$ARCH/os/Packages/o/openldap-clients-$LDAPVER.rpm" \
                      "$VAULT/BaseOS/$ARCH/os/Packages/o/openldap-compat-$LDAPVER.rpm" \
                      "$VAULT/plus/$ARCH/os/Packages/o/openldap-servers-$LDAPVER.rpm" \
    && dnf install -y 'dnf-command(versionlock)' \
    && dnf versionlock add openldap openldap-clients openldap-compat openldap-servers

RUN dnf install -y nano jq xmlstarlet nc httpd mod_ssl https://archive.fedoraproject.org/pub/archive/epel/9.3/Everything/x86_64/Packages/p/phpldapadmin-1.2.6.6-1.el9.noarch.rpm \
    && dnf module -y enable postgresql:15 \
    && dnf install -y postgresql-server postgresql-contrib \
    && dnf install -y --setopt=tsflags=nodocs epel-release \
    && dnf install -y supervisor \
    && dnf install -y shibboleth-3.4.1

# notes:
# list availables repos: `dnf repolist all`


# Init ldap and add basic schemas and OU's
COPY container_files/ldap/ /tmp/base/ldap/

# cp /usr/share/openldap-servers/DB_CONFIG.example /var/lib/ldap/DB_CONFIG \
#     && mkdir -p /var/ldap/example \
#     && chown -R ldap:ldap /var/lib/ldap /etc/openldap/slapd.d /var/ldap
RUN chown -R ldap:ldap /var/lib/ldap /etc/openldap/slapd.d \
    && (/usr/sbin/slapd -h "ldap:/// ldaps:/// ldapi:///" -u ldap &) \
    && while ! nc -z localhost 389 > /dev/null; do echo waiting for ldap to start; sleep 1; done \
    && ldapmodify -Y EXTERNAL -H ldapi:/// -f /tmp/base/ldap/domain.ldif \
    && ldapadd -H ldapi:/// -f /etc/openldap/schema/cosine.ldif \
    && ldapadd -H ldapi:/// -f /etc/openldap/schema/inetorgperson.ldif \
    && ldapadd -H ldapi:/// -f /etc/openldap/schema/nis.ldif \
    && ldapadd -H ldapi:/// -f /tmp/base/ldap/memberOf.ldif \
    && ldapadd -H ldapi:/// -f /tmp/base/ldap/eduperson.ldif \
    && ldapadd -x -D cn=root,dc=internet2,dc=edu -w password -f /tmp/base/ldap/ou-and-admin.ldif \
    && ldapadd -x -D cn=root,dc=internet2,dc=edu -w password -f /tmp/base/ldap/users.ldif \
    && pkill -HUP slapd \
    && while nc -z localhost 389 > /dev/null; do echo waiting for ldap to stop; sleep 1; done


# Init grouper databases and grouper, needs ldap and db to be up
COPY container_files/usr-local-bin/* /usr/local/bin/
COPY container_files/grouper/conf /opt/grouper/grouperWebapp/WEB-INF/classes/
COPY container_files/postgres/*.sql /tmp/base/postgres/

RUN . /usr/local/bin/library.sh \
    && . /usr/local/bin/librarySetupPipe.sh \
    && setupPipe_logging \
    && (/usr/sbin/slapd -h "ldap:/// ldaps:/// ldapi:///" -u ldap &) \
    && while ! nc -z localhost 389 > /dev/null; do echo waiting for ldap to start; sleep 1; done \
    && su -l postgres -c /usr/bin/initdb \
    && sudo mkdir /var/run/postgresql \
    && sudo chown postgres:postgres /var/run/postgresql \
    && su -l postgres -c "pg_ctl -D /var/lib/pgsql/data -l /tmp/pg_logfile start" \
    && while ! nc -z localhost 5432 > /dev/null; do echo waiting for postgres to start; sleep 3; done \
    && for file in /tmp/base/postgres/*.sql; do echo $file; psql -U postgres -f $file; done \
    && cd /opt/grouper/grouperWebapp/WEB-INF \
    && ./bin/gsh.sh /dev/null \
    && pkill -HUP slapd \
    && while nc -z localhost 389 > /dev/null; do echo waiting for ldap to stop; sleep 1; done \
    && su -l postgres -c "pg_ctl -D /var/lib/pgsql/data stop" \
    && while nc -z localhost 5432 > /dev/null; do echo waiting for postgres to stop; sleep 1; done

#    && (cp ./classes/log4j2.xml.debug ./classes/log4j2.xml; ./bin/gsh.sh -registry -check -runscript -noprompt; cat -n /tmp/logpipe) \

# overwrite max_connections and other properties
COPY container_files/postgres/postgresql.conf /var/lib/pgsql/data/postgresql.conf
COPY container_files/postgres/pg_hba.conf /var/lib/pgsql/data/pg_hba.conf

## Built-in script postgresql-setup does not work due to systemd; use initdb script instead
#&& postgresql-setup --initdb


# Install IDP
COPY --from=idp /opt/shibboleth-idp/ /opt/shibboleth-idp/

COPY container_files/shibboleth-idp/ /opt/shibboleth-idp/

RUN chown -R tomcat /opt/shibboleth-idp/ \
    && chmod -R 700 /opt/shibboleth-idp/ \
    && ANT_OPTS="-Didp.noprompt=true -Didp.target.dir=/opt/shibboleth-idp" /opt/shibboleth-idp/bin/build.sh


# From I2 Shib-SP, generate Apache cert
# Self-signed for localhost with a subjectAltName: browsers and other clients (e.g. MCP clients) only
# match the hostname against the SAN and ignore the CN, so without it the cert is invalid for every
# hostname and cannot be trusted at all (GRP-7239)
RUN openssl req -x509 -nodes -newkey rsa:2048 -days 1825 -subj "/CN=localhost" \
    -addext "subjectAltName=DNS:localhost,IP:127.0.0.1" -batch \
    -keyout /etc/pki/tls/private/localhost.key -out /etc/pki/tls/certs/localhost.crt


 # Needed for phpldapadmin CGI
 RUN mkdir -p /run/php-fpm/


# Install pgAdmin (ref: https://www.pgadmin.org/download/pgadmin-4-rpm/)

#RUN rpm -i https://ftp.postgresql.org/pub/pgadmin/pgadmin4/yum/pgadmin4-redhat-repo-2-1.noarch.rpm \
#    && dnf -y install pgadmin4-web

# We will overwrite the generated database with almost the same, but with the server entry added
#COPY container_files/pgadmin/ /tmp/base/pgadmin/

#RUN PGADMIN_SETUP_EMAIL=postgres@localhost.localdomain PGADMIN_SETUP_PASSWORD='Example123' /usr/pgadmin4/bin/setup-web.sh --yes \
#    && /usr/bin/cp -p /tmp/base/pgadmin/pgadmin4.db /var/lib/pgadmin/pgadmin4.db \
#    && chown apache:apache /var/lib/pgadmin/pgadmin4.db \
#    && httpd \
#    && curl http://127.0.0.1/pgadmin4/ \
#    && pkill httpd \
#    && rm -f /run/httpd/httpd.pid


RUN mkdir /var/lib/mailpit \
    && INSTALL_PATH=/opt/mailpit/bin sh < <(curl -sL https://raw.githubusercontent.com/axllent/mailpit/develop/install.sh)


# Copy general support files
COPY container_files/etc/ /etc/
COPY container_files/shibboleth-sp/ /etc/shibboleth/
COPY container_files/tomcat/ /opt/tomcat/
COPY container_files/httpd/* /etc/httpd/conf.d/
COPY container_files/tier-support/* /opt/tier-support/
COPY container_files/tls/host-key.pem  /etc/pki/tls/private/
COPY container_files/tls/* /etc/pki/tls/certs/
COPY container_files/var-www-html/ /var/www/html/

#COPY container_files/usr/share/ /usr/share/


#RUN chmod +rx /var/www/html/app/index.py \
#    && rm -f /tmp/loghttpd /tmp/logpipe /tmp/logshibd /tmp/logsuperd /tmp/logtomcat /tmp/pg_logfile 

## Get Apache logging into pipe
RUN sed -i 's/TransferLog logs\/ssl_access_log/TransferLog \/tmp\/tomcat_access_log/g' /etc/httpd/conf.d/ssl.conf

# Recovered from 4.x container
# Note: unable to set GROUPER_TOMCAT_LOG_ACCESS=true because tomcat user can't write to /dev/stdout (the v6 valve target)
ENV GROUPER_USE_PIPES=true \
    GROUPER_LOG_TO_PIPE=true \
    GROUPER_RUN_APACHE=true \
    GROUPER_RUN_SHIB_SP=true \
    GROUPER_SHIB_LOG_USE_PIPE=true \
    GROUPER_TOMCAT_AJP_PORT=8009 \
    GROUPER_TOMCAT_HTTPS_PORT=-1 \
    GROUPER_WS_GROUPER_AUTH=true


# Workaround for 5.7.0 issue, GRP-5246: Tomcat rewrite valve should be opt-in or have a way to opt out
RUN touch /opt/tomcat/conf/Catalina/localhost/rewrite.config


# note 5005 is for remote Java debugging
# 1025 is mail catcher SMTP server (direct access)
# 8025 is mail catcher HTTP server (direct access)

EXPOSE 389 636 5432 443 8080 8443 5005 1025 8025

CMD ["grouper"]
