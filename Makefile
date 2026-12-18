# Builds the IMS media server image: imenco/antmediaserver:<AMS version>-<console version>
# Needs the AMS zip named in ams.env in ams/ (see README.md). Works the same on any OS with Docker.

include ams.env

IMAGE ?= imenco/antmediaserver
CONSOLE_VERSION ?= $(patsubst v%,%,$(shell git describe --tags --always --dirty))
TAG ?= $(AMS_VERSION)-$(CONSOLE_VERSION)
BUILD = docker buildx build --platform linux/amd64 -t $(IMAGE):$(TAG) \
	--build-arg AMS_ZIP=$(AMS_ZIP) --build-arg AMS_INSTALLER_COMMIT=$(AMS_INSTALLER_COMMIT) --build-arg UBUNTU_VERSION=$(UBUNTU_VERSION)

.PHONY: build push console run

# Build the image into the local Docker
build:
	$(BUILD) --load .

# Build and push to Docker Hub. Releases are pushed by CI from tags; this is for emergencies.
push:
	$(BUILD) --push .

# Only the Angular console, to check it builds; doesn't need the AMS zip
console:
	docker buildx build --target console .

# Run the built image locally with its data in ./.data
run:
	docker run --rm -it --network host -v "$(CURDIR)/.data:/usr/local/antmedia/data" $(IMAGE):$(TAG)
