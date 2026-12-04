#!/bin/bash

# Builds one GTE student instance on EC2.  Run as root by internal/userdata.sh (the launch template
# user data), which downloads this file from the deploy branch named in internal/deploy-branch.txt on
# master and passes that branch in GROUPER_GTE_BRANCH.  Everything that used to be pasted into the AWS
# user data lives here, so a new training only needs deploy-branch.txt changed, never AWS.
#
# The instance needs:
#   - a tag GTE-userKey = the student's key
#   - an SSM SecureString parameter gte-training/<GTE-userKey>/pwd with the student's password
#   - an instance role that allows ec2:DescribeTags and ssm:GetParameter (with decrypt) for the above

export AWS_DEFAULT_REGION=us-east-2
export AWS_ACCOUNT=626413038627

# The branch comes from userdata.sh; fail fast if it was not passed
export GROUPER_GTE_BRANCH="${GROUPER_GTE_BRANCH:?}"
export GROUPER_GTE_DOCKER_BRANCH="$GROUPER_GTE_BRANCH"

# Where the student helper scripts (gte, gte-gsh, ...) are downloaded from
GTE_RAW_BASE="https://raw.githubusercontent.com/Internet2-Grouper/grouper-training/$GROUPER_GTE_BRANCH"

echo "$GROUPER_GTE_BRANCH" > /root/grouperGteBranch.txt
chmod a+r /root/grouperGteBranch.txt
echo "$GROUPER_GTE_DOCKER_BRANCH" > /root/grouperGteDockerBranch.txt
chmod a+r /root/grouperGteDockerBranch.txt

# Keep students out until the box is fully built; sshd is started again at the end
systemctl stop sshd.service

yum -y update
yum -y install wget nano jq docker

# Look up this instance's student key (instance tag) and password (SSM), via IMDSv2
TOKEN=$(curl -X PUT "http://169.254.169.254/latest/api/token" -H "X-aws-ec2-metadata-token-ttl-seconds: 21600")
INSTANCE_ID=$(curl -H "X-aws-ec2-metadata-token: $TOKEN" -s http://169.254.169.254/latest/meta-data/instance-id)

SUBJECT_ID=$(aws ec2 describe-tags --filters "Name=resource-id,Values=$INSTANCE_ID" --query "Tags[?Key=='GTE-userKey'].Value" --output text)
PASS=$(aws ssm get-parameter --name "arn:aws:ssm:${AWS_DEFAULT_REGION}:${AWS_ACCOUNT}:parameter/gte-training/${SUBJECT_ID}/pwd"  --with-decryption | jq .Parameter.Value --raw-output)

# Never log the password itself, only its length
if [[ ${#PASS} -lt 8 ]]; then
    echo "Could not retrieve password for $SUBJECT_ID"
    exit 1
else
    echo "Retrieved credentials. SUBJECT_ID=$SUBJECT_ID, PASS length ${#PASS}"
fi


groupadd -g 1002 student

# Make the student account
#useradd -u 1002 -g 1002 -m -p $ENCRYPTED_PASS student

useradd -u 1002 -g 1002 -m student
echo "student:$PASS" | chpasswd


#pip3 install docker-compose

curl -L https://github.com/docker/compose/releases/latest/download/docker-compose-$(uname -s)-$(uname -m) -o /usr/local/bin/docker-compose
chmod +x /usr/local/bin/docker-compose

systemctl start docker

# Pre-pull the images so the student does not wait on them.  201.end and 401.end are not published.
docker pull "tier/gte:base-$GROUPER_GTE_DOCKER_BRANCH"
docker pull "tier/gte:101.1.1-$GROUPER_GTE_DOCKER_BRANCH"
#docker pull "tier/gte:201.end-$GROUPER_GTE_DOCKER_BRANCH"
#docker pull "tier/gte:401.end-$GROUPER_GTE_DOCKER_BRANCH"


# Add the student account to docker group.
#usermod -aG docker student

# Student uses sudo to become root.
usermod -G wheel,docker student

echo '%wheel ALL=(ALL) NOPASSWD: ALL' > /etc/sudoers.d/99wheel

sed -i "s|PasswordAuthentication no|PasswordAuthentication yes|g" /etc/ssh/sshd_config
#sed -i "s|ChallengeResponseAuthentication no|ChallengeResponseAuthentication yes|g" /etc/ssh/sshd_config
#sed -i "s|#ChallengeResponseAuthentication no|ChallengeResponseAuthentication yes|g" /etc/ssh/sshd_config

cd /home/student/ || exit 2

cat <<EOF >> /home/student/.bashrc
#################### Local Customizations #################

# Prevent ctrl-D from exiting the shell
export IGNOREEOF=100

# -X to prevent less from clearing the screen on exit; -F to exit if just one screen; -R needed for colors, otherwise git pager is messed up
export LESS="-XFR"

export PATH=/home/student:\$PATH
EOF


wget "$GTE_RAW_BASE/gte"
wget "$GTE_RAW_BASE/gte-gsh"
wget "$GTE_RAW_BASE/gte-logs"
wget "$GTE_RAW_BASE/gte-shell"
wget "$GTE_RAW_BASE/README.md"

chown student.student /home/student/*

chmod +x /home/student/gte
chmod +x /home/student/gte-gsh
chmod +x /home/student/gte-logs
chmod +x /home/student/gte-shell

# Start the first exercise so the GTE is up when the student logs in
/home/student/gte --ldap 101.1.1

sleep 60

systemctl start sshd.service

echo "Success (instance-id=$INSTANCE_ID)"
exit 0
