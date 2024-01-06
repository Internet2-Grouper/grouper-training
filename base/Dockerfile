FROM tier/shib-idp:4.3.1_20231218 as idp

#FROM i2incommon/grouper:4.10.2 as grouper4

# Grouper version for the entire GTE
FROM i2incommon/grouper:5.7.0

# Disable docker HEALTHCHECK inherited from tier/shib-sp
HEALTHCHECK NONE

LABEL author="tier-packaging@internet2.edu <tier-packaging@internet2.edu>" \
      Vendor="Internet2" \
      ImageType="Grouper" \
      ImageName="Grouper Training" \
      Version="202403" \
      ImageOS=rocky8

ENV ENV=training \
    USERTOKEN=gte-base


# Add shib-sp repo (similar to base shib-sp image build)
COPY container_files/repos/shibboleth.repo /etc/yum.repos.d/security:shibboleth.repo

# Basic packages, add postgres, plus add back apache, supervisord, and shibboleth
# Add postgres (list available versions with `dnf module list postgresql`)
#    Ref: https://www.baeldung.com/ops/postgresql-docker-setup
#    Ref: https://www.digitalocean.com/community/tutorials/how-to-install-and-use-postgresql-on-rocky-linux-8
RUN dnf install -y nano nc openldap-clients httpd mod_ssl https://archive.fedoraproject.org/pub/archive/epel/8.7/Everything/x86_64/Packages/p/phpldapadmin-1.2.6.3-1.el8.noarch.rpm \
    && dnf install -y 'dnf-command(config-manager)' \
    && dnf config-manager --set-enabled powertools \
    && dnf install -y openldap-servers \
    && dnf install -y --setopt=tsflags=nodocs epel-release \
    && dnf install -y supervisor \
    && dnf install -y shibboleth-3.4.1 \
    && dnf module -y enable postgresql:15 \
    && dnf install -y postgresql-server postgresql-contrib


# Install pgAdmin (ref: https://www.pgadmin.org/download/pgadmin-4-rpm/)
RUN rpm -i https://ftp.postgresql.org/pub/pgadmin/pgadmin4/yum/pgadmin4-redhat-repo-2-1.noarch.rpm \
    && dnf -y install pgadmin4-web


# Init ldap and add basic schemas and OU's
COPY container_files/ldap/ /tmp/base/ldap/

RUN cp /usr/share/openldap-servers/DB_CONFIG.example /var/lib/ldap/DB_CONFIG \
    && mkdir -p /var/ldap/example \
    && chown -R ldap:ldap /var/lib/ldap /etc/openldap/slapd.d /var/ldap \
    && (/usr/sbin/slapd -h "ldap:/// ldaps:/// ldapi:///" -u ldap &) \
    && while ! nc -z localhost 389 > /dev/null; do echo waiting for ldap to start; sleep 1; done \
    && ldapmodify -Y EXTERNAL -H ldapi:/// -f /tmp/base/ldap/domain.ldif \
    && ldapadd -H ldapi:/// -f /etc/openldap/schema/cosine.ldif \
    && ldapadd -H ldapi:/// -f /etc/openldap/schema/inetorgperson.ldif \
    && ldapadd -H ldapi:/// -f /tmp/base/ldap/memberOf.ldif \
    && ldapadd -H ldapi:/// -f /tmp/base/ldap/eduPerson.ldif \
    && ldapadd -x -D cn=root,dc=internet2,dc=edu -w password -f /tmp/base/ldap/users.ldif \
    && pkill -HUP slapd \
    && while nc -z localhost 389 > /dev/null; do echo waiting for ldap to stop; sleep 1; done


# install Go app for MailHog
RUN dnf install -y golang \
    && go install github.com/mailhog/MailHog@v1.0.1


# Init grouper databases and grouper, needs ldap and db to be up
COPY container_files/grouper/conf /opt/grouper/grouperWebapp/WEB-INF/classes/
COPY container_files/postgres/00-init_dbs_and_users.sql /tmp/base/postgres/00-init_dbs_and_users.sql

RUN (/usr/sbin/slapd -h "ldap:/// ldaps:/// ldapi:///" -u ldap &) \
    && while ! nc -z localhost 389 > /dev/null; do echo waiting for ldap to start; sleep 1; done \
    && su -l postgres -c /usr/bin/initdb \
    && su -l postgres -c "pg_ctl -D /var/lib/pgsql/data -l /tmp/pg_logfile start" \
    && while ! nc -z localhost 5432 > /dev/null; do echo waiting for postgres to start; sleep 3; done \
    && psql -U postgres -f /tmp/base/postgres/00-init_dbs_and_users.sql \
    && cd /opt/grouper/grouperWebapp/WEB-INF \
    && ./bin/gsh.sh -registry -check -runscript -noprompt \
    && pkill -HUP slapd \
    && while nc -z localhost 389 > /dev/null; do echo waiting for ldap to stop; sleep 1; done \
    && su -l postgres -c "pg_ctl -D /var/lib/pgsql/data stop" \
    && while nc -z localhost 5432 > /dev/null; do echo waiting for postgres to stop; sleep 1; done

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
RUN openssl req -new -nodes -newkey rsa:2048 -subj "/commonName=localhost.localdomain" -batch -keyout /etc/pki/tls/private/localhost.key -out localhost.csr \
    && openssl x509 -req -days 1825 -in localhost.csr -signkey /etc/pki/tls/private/localhost.key -out /etc/pki/tls/certs/localhost.crt


 # Needed for phpldapadmin CGI
 RUN mkdir -p /run/php-fpm/


# Copy general support files
COPY container_files/etc/ /etc/
COPY container_files/shibboleth-sp/ /etc/shibboleth/
COPY container_files/tomcat/ /opt/tomcat/
COPY container_files/httpd/* /etc/httpd/conf.d/
COPY container_files/tier-support/* /opt/tier-support/
COPY container_files/tls/host-key.pem  /etc/pki/tls/private/
COPY container_files/tls/* /etc/pki/tls/certs/
COPY container_files/var-www-html/ /var/www/html/
COPY container_files/usr-local-bin/* /usr/local/bin/

#COPY container_files/usr/share/ /usr/share/


#RUN chmod +rx /var/www/html/app/index.py \
#    && rm -f /tmp/loghttpd /tmp/logpipe /tmp/logshibd /tmp/logsuperd /tmp/logtomcat /tmp/pg_logfile 


# Recovered from 4.x container
ENV GROUPER_USE_PIPES=true \
    GROUPER_LOG_TO_PIPE=true \
    GROUPER_RUN_APACHE=true \
    GROUPER_RUN_SHIB_SP=true \
    GROUPER_SHIB_LOG_USE_PIPE=true \
    GROUPER_TOMCAT_LOG_ACCESS=true \
    GROUPER_TOMCAT_AJP_PORT=8009 \
    GROUPER_TOMCAT_HTTPS_PORT=-1 \
    GROUPER_WS_GROUPER_AUTH=true

# Workaround for 5.7.0 issue, GRP-5246: Tomcat rewrite valve should be opt-in or have a way to opt out
RUN touch /opt/tomcat/conf/Catalina/localhost/rewrite.config


# note 5005 is for remote Java debugging
# 1025 is MailHog SMTP server
# 8025 is MailHog HTTP server

EXPOSE 389 636 5432 443 8080 8443 5005 1025 8025

CMD ["grouper"]

## ===========================================================
#
#RUN false
#
#RUN dnf install -y procps-ng nano nc mariadb mariadb-server openldap-clients php php-json php-mysqlnd golang https://archive.fedoraproject.org/pub/archive/epel/8.7/Everything/x86_64/Packages/p/phpldapadmin-1.2.6.3-1.el8.noarch.rpm \
#    && dnf install -y 'dnf-command(config-manager)' \
#    && dnf config-manager --set-enabled powertools \
#    && dnf install -y openldap-servers \
#    && dnf clean all
#
#RUN mkdir -p /tmp/phpmyadmin \
#    && cd /tmp/phpmyadmin \
#    && wget https://files.phpmyadmin.net/phpMyAdmin/5.2.1/phpMyAdmin-5.2.1-all-languages.zip \
#    && unzip phpMyAdmin-*.zip \
#    && mv phpMyAdmin-*-all-languages /usr/share/phpmyadmin \
#    && mkdir -p /run/php-fpm/ /usr/share/phpmyadmin/tmp/
#
#COPY container_files/seed-data/ /seed-data/
#
## TODO get the my.cnf from the old server. These files are in cnf.d and don't have a lot of variables
#RUN mysql_install_db --force \
#    && chown -R mysql:mysql /var/lib/mysql/ /var/log/mariadb \
#    && sed -i 's/^\(bind-address\s.*\)/# \1/' /etc/my.cnf.d/mariadb-server.cnf \
#    && sed -i 's/^\(log_error\s.*\)/# \1/' /etc/my.cnf \
#    && sed -i 's/\[mysqld\]/\[mysqld\]\ncharacter_set_server = utf8/' /etc/my.cnf \
#    && sed -i 's/\[mysqld\]/\[mysqld\]\ncollation_server = utf8_general_ci/' /etc/my.cnf \
#    && sed -i 's/\[mysqld\]/\[mysqld\]\nport = 3306/' /etc/my.cnf \
#    && cat  /etc/my.cnf \
#    && echo "/usr/bin/mysqld_safe &" > /tmp/config \
#    && echo "mysqladmin --silent --wait=30 ping || exit 1" >> /tmp/config \
#    && echo "mysql -e 'CREATE USER \"root\"@\"%\"; GRANT ALL PRIVILEGES ON *.* TO \"root\"@\"%\" WITH GRANT OPTION; FLUSH PRIVILEGES'" >> /tmp/config \
#    && echo "mysql -e 'CREATE DATABASE grouper CHARACTER SET utf8 COLLATE utf8_bin;'" >> /tmp/config \
#    && bash /tmp/config \
#    && rm -f /tmp/config
##    && mysql grouper < /seed-data/sisData.sql
#
## TODO error ERROR 1133 (28000) at line 1: Can't find any matching row in the user table
#
## On Rocky Linux, slapd defaults to mdg not hdb
## use `ldapsearch -H ldapi:/// -Y EXTERNAL -b "cn=config" -LLL -Q "olcDatabase=*" dn` to config
#
## On Rocky, don't need to import module memberOf (`cat /etc/openldap/slapd.d/cn=config/cn=module{0}.ldif`)
#
#RUN cp /usr/share/openldap-servers/DB_CONFIG.example /var/lib/ldap/DB_CONFIG \
#    && mkdir -p /var/ldap/example \
#    && chown -R ldap:ldap /var/lib/ldap /etc/openldap/slapd.d /var/ldap \
#    && (/usr/sbin/slapd -h "ldap:/// ldaps:/// ldapi:///" -u ldap &) \
#    && while ! nc -z localhost 389 > /dev/null; do echo waiting for ldap to start; sleep 1; done \
#    && ldapmodify -Y EXTERNAL -H ldapi:/// -f /seed-data/domain.ldif \
#    && ldapadd -H ldapi:/// -f /etc/openldap/schema/cosine.ldif \
#    && ldapadd -H ldapi:/// -f /etc/openldap/schema/inetorgperson.ldif \
#    && ldapadd -H ldapi:/// -f /seed-data/memberOf.ldif \
#    && ldapadd -H ldapi:/// -f /seed-data/eduPerson.ldif \
#    && ldapadd -x -D cn=root,dc=internet2,dc=edu -w password -f /seed-data/users.ldif \
#    && pkill -HUP slapd \
#    && while nc -z localhost 389 > /dev/null; do echo waiting for ldap to stop; sleep 1; done
#
## install Go app for MailHog
#RUN dnf install -y golang \
#    && go install github.com/mailhog/MailHog@v1.0.1
#
#COPY container_files/grouper/conf /opt/grouper/grouperWebapp/WEB-INF/classes/
##COPY container_files/conf/grouperText/* /opt/grouper/grouperWebapp/WEB-INF/classes/grouperText/
#
#RUN (/usr/sbin/slapd -h "ldap:/// ldaps:/// ldapi:///" -u ldap &) \
#    && while ! nc -z localhost 389 > /dev/null; do echo waiting for ldap to start; sleep 1; done; \
#    (mysqld_safe & ) \
#    && while ! nc -z localhost 3306 > /dev/null; do echo waiting for mysqld to start; sleep 3; done; \
#    cd /opt/grouper/grouperWebapp/WEB-INF/bin \
#    && ./gsh.sh -registry -check -runscript -noprompt \
#    && pkill -HUP slapd \
#    && while nc -z localhost 389 > /dev/null; do echo waiting for ldap to stop; sleep 1; done; \
#    pkill -u mysql mysqld \
#    && while nc -z localhost 3306 > /dev/null; do echo waiting for mysqld to stop; sleep 1; done
#
#COPY --from=idp /opt/shibboleth-idp/ /opt/shibboleth-idp/
#
#COPY container_files/etc/ /etc/
#COPY container_files/httpd/* /etc/httpd/conf.d/
#COPY container_files/shibboleth-idp/ /opt/shibboleth-idp/
#COPY container_files/shibboleth-sp/* /etc/shibboleth/
#COPY container_files/tomcat/ /opt/tomcat/
#COPY container_files/tier-support/* /opt/tier-support/
#COPY container_files/tls/host-key.pem  /etc/pki/tls/private/
#COPY container_files/tls/* /etc/pki/tls/certs/
#COPY container_files/usr-local-bin/* /usr/local/bin/
#COPY container_files/var-www-html/ /var/www/html/
#COPY container_files/usr/share/ /usr/share/
#
##RUN cp /opt/tier-support/grouper.xml /opt/tier-support/grouper-ws.xml /opt/tomcat/conf/Catalina/localhost/ \
#RUN chown -R tomcat /opt/shibboleth-idp/ \
#    && chmod -R 700 /opt/shibboleth-idp/ \
#    && chmod +rx /var/www/html/app/index.py \
#    && ANT_OPTS="-Didp.noprompt=true -Didp.target.dir=/opt/shibboleth-idp" /opt/shibboleth-idp/bin/build.sh \
#    && chmod go-w /usr/share/phpmyadmin/config.inc.php
#
#
#RUN chown -R tomcat:tomcat /opt/grouper/grouperWebapp
#RUN chown -R tomcat:tomcat /opt/tomcat
#RUN chown -R apache:apache /usr/share/phpmyadmin/tmp/
#
#ENV GROUPER_START_DELAY_SECONDS=10 \
#    GROUPER_WS_GROUPER_AUTH=true
#
## note 5005 is for remote Java debugging
## 1025 is MailHog SMTP server
## 8025 is MailHog HTTP server
#EXPOSE 389 3306 8080 5005 1025 8025
#
#CMD ["grouper"]
