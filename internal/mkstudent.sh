#!/bin/bash

# GROUPER_GTE_BRANCH is set by userdata.sh from internal/deploy-branch.txt on master
export GROUPER_GTE_BRANCH="${GROUPER_GTE_BRANCH:?}"
export GROUPER_GTE_DOCKER_BRANCH="$GROUPER_GTE_BRANCH"

echo "$GROUPER_GTE_BRANCH" > /root/grouperGteBranch.txt
chmod a+r /root/grouperGteBranch.txt
echo "$GROUPER_GTE_DOCKER_BRANCH" > /root/grouperGteDockerBranch.txt
chmod a+r /root/grouperGteDockerBranch.txt

yum -y update
yum -y install java-1.8.0-openjdk java-1.8.0-openjdk-devel wget mlocate emacs nano nslookup mlocate patch gawk jq

yum -y install docker

#pip3 install docker-compose

curl -L https://github.com/docker/compose/releases/latest/download/docker-compose-$(uname -s)-$(uname -m) -o /usr/local/bin/docker-compose
chmod +x /usr/local/bin/docker-compose

systemctl start docker

docker pull "tier/gte:base-$GROUPER_GTE_DOCKER_BRANCH"
docker pull "tier/gte:101.1.1-$GROUPER_GTE_DOCKER_BRANCH"
docker pull "tier/gte:201.end-$GROUPER_GTE_DOCKER_BRANCH"
docker pull "tier/gte:401.end-$GROUPER_GTE_DOCKER_BRANCH"


# Who am i?
MY_IP=$(curl icanhazip.com)

# Generate a password
PASS=$(od -An -N32 -i /dev/random | md5sum | cut -c1-8)
#PASS=Gmg86m3ZYalbiaohvaTZ
#ENCRYPTED_PASS=$(perl -e 'print crypt($ARGV[0], "password")' $PASS)

groupadd -g 1002 student

# Make the student account
#useradd -u 1002 -g 1002 -m -p $ENCRYPTED_PASS student

useradd -u 1002 -g 1002 -m student
echo "student:$PASS" | chpasswd

# Add the student account to docker group.
#usermod -aG docker student

# Student uses sudo to become root. 
usermod -G wheel,docker student

echo '%wheel ALL=(ALL) NOPASSWD: ALL' > /etc/sudoers.d/99wheel

sed -i "s|PasswordAuthentication no|PasswordAuthentication yes|g" /etc/ssh/sshd_config
#sed -i "s|ChallengeResponseAuthentication no|ChallengeResponseAuthentication yes|g" /etc/ssh/sshd_config
#sed -i "s|#ChallengeResponseAuthentication no|ChallengeResponseAuthentication yes|g" /etc/ssh/sshd_config

systemctl restart sshd.service

cd /home/student/

echo >> /home/student/.bashrc
echo 'export PATH=/home/student:$PATH' >> /home/student/.bashrc
echo >> /home/student/.bashrc

wget "https://raw.githubusercontent.com/Internet2-Grouper/grouper-training/$GROUPER_GTE_BRANCH/gte"
wget "https://raw.githubusercontent.com/Internet2-Grouper/grouper-training/$GROUPER_GTE_BRANCH/gte-gsh"
wget "https://raw.githubusercontent.com/Internet2-Grouper/grouper-training/$GROUPER_GTE_BRANCH/gte-logs"
wget "https://raw.githubusercontent.com/Internet2-Grouper/grouper-training/$GROUPER_GTE_BRANCH/gte-shell"
wget "https://raw.githubusercontent.com/Internet2-Grouper/grouper-training/$GROUPER_GTE_BRANCH/README.md"

chown student.student /home/student/*

chmod +x /home/student/gte
chmod +x /home/student/gte-gsh
chmod +x /home/student/gte-logs
chmod +x /home/student/gte-shell

updatedb

# Echo the IP and password with no whitespace so it doesnt wrap
echo "abcdefg12345678,$MY_IP,$PASS,"

#pip3 install urllib3==1.26.6