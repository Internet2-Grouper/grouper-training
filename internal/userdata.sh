#!/bin/bash

# The vetted branch to deploy is named in internal/deploy-branch.txt on master
BASE="https://github.internet2.edu/docker/grouper_training/raw"

yum -y install wget
BRANCH=$(curl -fsS "$BASE/master/internal/deploy-branch.txt" | tr -d '[:space:]')
if [[ ! "$BRANCH" =~ ^[A-Za-z0-9._-]+$ ]]; then
  echo "ERROR: could not determine deploy branch from master (got '$BRANCH')"
  exit 1
fi

cd /root
wget "$BASE/$BRANCH/internal/mkstudent.sh"
chmod +x mkstudent.sh
GROUPER_GTE_BRANCH="$BRANCH" /root/mkstudent.sh
