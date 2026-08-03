#!/bin/bash

source ./buildVersion.sh
echo "Building tier/gte version ${VERSION_TAG}"
docker build --pull --tag=tier/gte:base-${VERSION_TAG} base/
#docker build --progress=plain --pull --tag=tier/gte:base-${VERSION_TAG} base/
#--build-arg BUILDKIT_SANDBOX_HOSTNAME=grouperbuildhost

result=$?
if [ "$result" -ne 0 ]; then
    echo "Build in base exited with status $result"
    exit $result
fi

#EXERCISE_FOLDERS="ex101 ex201 ex401"
EXERCISE_FOLDERS="ex101"
for lesson in $EXERCISE_FOLDERS; do
  pushd $lesson
  ./manualBuild.sh
  result=$?
  if [ "$result" -ne 0 ]; then
      echo "Build in $lesson exited with status $result"
      exit $result
  fi
  popd
done

if [[ "$OSTYPE" == "darwin"* ]]; then
  say full build complete
fi

exit $result
