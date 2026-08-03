source ../buildVersion.sh
echo "Building gte:101 version ${VERSION_TAG}"
docker build --progress=plain --build-arg VERSION_TAG=${VERSION_TAG} --tag=tier/gte:101.1.1-${VERSION_TAG} ex101.1.1
##--build-arg BUILDKIT_SANDBOX_HOSTNAME=grouperbuildhost

if [[ "$OSTYPE" == "darwin"* ]]; then
  say exercises for 101 build complete
fi
